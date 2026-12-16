// Full-resolution (1k) ground and paving materials from the web build into
// assets/hd/<slug>-{color,normal,orm}.png, plus the stone-wall model's own
// textures (best LOD the web ships) as assets/hd/stone-wall-*.png.
// Usage: node tools/export-hd-materials.mjs <likegta root> <godot root>
import fs from 'node:fs';
import path from 'node:path';
import {makeConverter} from './convert-glb.mjs';

const [src,out]=process.argv.slice(2);
const {convert,transcode}=await makeConverter(src);
const dest=path.join(out,'assets/hd');
fs.mkdirSync(dest,{recursive:true});
const root=path.join(src,'public/tevy/materials');
for(const slug of fs.readdirSync(root)){
 for(const map of ['color','normal','orm']){
  const file=path.join(root,slug,'v1',`${map}-1k.ktx2`);
  if(!fs.existsSync(file))continue;
  fs.writeFileSync(path.join(dest,`${slug}-${map}.png`),transcode(fs.readFileSync(file),2048));
  console.log(slug,map);
 }
}
// Stone wall: pull the embedded PNGs back out of the converted GLB.
const wall=path.join(src,'public/tevy/models/stone-wall');
const version=fs.readdirSync(wall).filter(v=>/^v\d+$/.test(v)).sort((a,b)=>+b.slice(1)-+a.slice(1))[0];
const lod=[0,1,2].map(i=>path.join(wall,version,`lod${i}.glb`)).find(f=>fs.existsSync(f));
const glb=convert(lod,2048);
const n=glb.readUInt32LE(12),j=JSON.parse(glb.subarray(20,20+n)),bin=glb.subarray(28+n);
const material=j.materials[0],pbr=material.pbrMetallicRoughness||{};
const pick={color:pbr.baseColorTexture,normal:material.normalTexture,orm:pbr.metallicRoughnessTexture};
for(const [map,ref] of Object.entries(pick)){
 if(!ref)continue;
 const view=j.bufferViews[j.images[j.textures[ref.index].source].bufferView];
 fs.writeFileSync(path.join(dest,`stone-wall-${map}.png`),bin.subarray(view.byteOffset||0,(view.byteOffset||0)+view.byteLength));
 console.log('stone-wall',map,path.basename(lod));
}
