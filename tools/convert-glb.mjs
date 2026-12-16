import fs from 'node:fs';
import path from 'node:path';
import vm from 'node:vm';
import os from 'node:os';
import {execFileSync} from 'node:child_process';
import {deflateSync,crc32} from 'node:zlib';
import {createRequire} from 'node:module';

export async function makeConverter(src){
 const require=createRequire(path.join(src,'package.json'));
 const {MeshoptDecoder}=require('meshoptimizer/decoder');
 await MeshoptDecoder.ready;
 const dir=path.join(src,'node_modules/three/examples/jsm/libs/basis');
 const basis=vm.runInThisContext('(function(module,exports,require,__dirname){'+fs.readFileSync(path.join(dir,'basis_transcoder.js'),'utf8')+'\nreturn BASIS;})')({},{},require,dir);
 const codec=await basis({wasmBinary:new Uint8Array(fs.readFileSync(path.join(dir,'basis_transcoder.wasm')))});
 codec.initializeBasis();
 function chunk(tag,data){
   const t=Buffer.from(tag),n=Buffer.alloc(4),c=Buffer.alloc(4);n.writeUInt32BE(data.length);
   c.writeUInt32BE(crc32(data,crc32(t)));return Buffer.concat([n,t,data,c]);
 }
 function png(data,w,h,cap){
   const factor=Math.max(1,Math.ceil(Math.max(w,h)/cap)),W=Math.ceil(w/factor),H=Math.ceil(h/factor);
   const raw=Buffer.alloc((W*4+1)*H);
   for(let y=0;y<H;y++) for(let x=0;x<W;x++){
     const a=(Math.min(h-1,y*factor)*w+Math.min(w-1,x*factor))*4;
     raw.set(data.subarray(a,a+4),y*(W*4+1)+1+x*4);
   }
   const hdr=Buffer.alloc(13);hdr.writeUInt32BE(W);hdr.writeUInt32BE(H,4);hdr[8]=8;hdr[9]=6;
   return Buffer.concat([Buffer.from([137,80,78,71,13,10,26,10]),chunk('IHDR',hdr),chunk('IDAT',deflateSync(raw)),chunk('IEND',Buffer.alloc(0))]);
 }
 function transcode(raw,cap){
   const f=new codec.KTX2File(new Uint8Array(raw));try{
     if(!f.isValid()||!f.startTranscoding())throw Error('invalid Basis texture');
     let mip=0;
     while(mip+1<f.getLevels()&&Math.max(f.getWidth()>>mip,f.getHeight()>>mip)>cap)mip++;
     const rgba=new Uint8Array(f.getImageTranscodedSizeInBytes(mip,0,0,13));
     if(!f.transcodeImage(rgba,mip,0,0,13,0,-1,-1))throw Error('Basis transcode failed');
     return png(rgba,Math.max(1,f.getWidth()>>mip),Math.max(1,f.getHeight()>>mip),cap);
   }finally{f.close();f.delete();}
 }
 function webpToPng(bytes,cap){
   const temp=fs.mkdtempSync(path.join(os.tmpdir(),'tevy-heritage-img-'));
   const input=path.join(temp,'source.webp'),out=path.join(temp,'texture.png');
   try {
     fs.writeFileSync(input,bytes);
     execFileSync('/usr/bin/sips',['-s','format','png','-Z',String(cap),input,'--out',out],{stdio:'pipe'});
     return fs.readFileSync(out);
   } finally {
     fs.rmSync(temp,{recursive:true,force:true});
   }
 }
 function convert(file,cap=512){
   const raw=fs.readFileSync(file),n=raw.readUInt32LE(12),j=JSON.parse(raw.subarray(20,20+n)),bin=raw.subarray(28+n),chunks=[];
   const imageViews=new Set((j.images||[]).filter(i=>i.mimeType==='image/ktx2').map(i=>i.bufferView));
   const webpViews=new Set((j.images||[]).filter(i=>i.mimeType==="image/webp").map(i=>i.bufferView));
   let size=0;
   for(const [idx,b] of j.bufferViews.entries()){
     const m=b.extensions?.EXT_meshopt_compression;
     let bytes;
     if(m){
       bytes=Buffer.alloc(m.count*m.byteStride);
       MeshoptDecoder.decodeGltfBuffer(bytes,m.count,m.byteStride,bin.subarray(m.byteOffset||0,(m.byteOffset||0)+m.byteLength),m.mode,m.filter);
       delete b.extensions.EXT_meshopt_compression;
       if(!Object.keys(b.extensions).length)delete b.extensions;
     }else bytes=bin.subarray(b.byteOffset||0,(b.byteOffset||0)+b.byteLength);
     if(imageViews.has(idx))bytes=transcode(bytes,cap);
     if(webpViews.has(idx))bytes=webpToPng(bytes,cap);
     b.buffer=0;b.byteOffset=size;b.byteLength=bytes.length;
     const pad=Buffer.alloc((4-bytes.length%4)%4);
     chunks.push(bytes,pad);size+=bytes.length+pad.length;
   }
   const attrs=new Set();
   for(const mesh of j.meshes||[]) for(const p of mesh.primitives){
     for(const map of [p.attributes,...(p.targets||[])])for(const [name,i] of Object.entries(map))if(!name.startsWith('JOINTS'))attrs.add(i);
   }
   const components={SCALAR:1,VEC2:2,VEC3:3,VEC4:4};
   const integer={5120:[1,'readInt8',127,true],5121:[1,'readUInt8',255,false],
     5122:[2,'readInt16LE',32767,true],5123:[2,'readUInt16LE',65535,false],5125:[4,'readUInt32LE',4294967295,false]};
   for(const i of attrs){
     const a=j.accessors[i],kind=integer[a.componentType];
     if(!kind)continue;
     if(a.sparse||a.bufferView===undefined)throw Error('unsupported sparse quantized mesh');
     const [step,read,div,signed]=kind,dim=components[a.type], raw=chunks[2*a.bufferView];
     const off=a.byteOffset||0,stride=j.bufferViews[a.bufferView].byteStride||step*dim;
     const buf=Buffer.alloc(a.count*dim*4), lows=Array(dim).fill(Infinity), highs=Array(dim).fill(-Infinity);
     for(let n=0;n<a.count;n++)for(let c=0;c<dim;c++){
       const v=raw[read](off+n*stride+c*step),f=a.normalized?(signed?Math.max(-1,v/div):v/div):v;
       buf.writeFloatLE(f,(n*dim+c)*4);
       lows[c]=Math.min(lows[c],f);highs[c]=Math.max(highs[c],f);
     }
     a.bufferView=j.bufferViews.length;a.byteOffset=0;a.componentType=5126;delete a.normalized;
     if(a.min)a.min=lows;if(a.max)a.max=highs;
     j.bufferViews.push({buffer:0,byteLength:buf.length,byteOffset:size,target:34962});
     chunks.push(buf,Buffer.alloc(0));size+=buf.length;
   }
   for(const i of j.images||[])if(imageViews.has(i.bufferView)||webpViews.has(i.bufferView))i.mimeType='image/png';
   for(const t of j.textures||[])if(t.extensions?.KHR_texture_basisu){
     t.source=t.extensions.KHR_texture_basisu.source;delete t.extensions.KHR_texture_basisu;
     if(!Object.keys(t.extensions).length)delete t.extensions;
   }
   for(const t of j.textures||[])if(t.extensions?.EXT_texture_webp){
     t.source=t.extensions.EXT_texture_webp.source;delete t.extensions.EXT_texture_webp;
     if(!Object.keys(t.extensions).length)delete t.extensions;
   }
   for(const k of ['extensionsUsed','extensionsRequired'])if(j[k])j[k]=j[k].filter(e=>!['EXT_meshopt_compression','KHR_texture_basisu','KHR_mesh_quantization','EXT_texture_webp'].includes(e));
   j.buffers=[{byteLength:size}];
   const text=Buffer.from(JSON.stringify(j)),pad=Buffer.alloc((4-text.length%4)%4,32),header=Buffer.alloc(20),bh=Buffer.alloc(8);
   header.write('glTF');header.writeUInt32LE(2,4);header.writeUInt32LE(28+text.length+pad.length+size,8);
   header.writeUInt32LE(text.length+pad.length,12);header.write('JSON',16);
   bh.writeUInt32LE(size);bh.writeUInt32LE(0x004e4942,4);
   return Buffer.concat([header,text,pad,bh,...chunks]);
 }
 return {convert,transcode};
}
