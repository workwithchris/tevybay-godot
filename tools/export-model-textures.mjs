// Extract real source texture detail without replacing meshes, rigs or UVs.
// Usage: node tools/export-model-textures.mjs <Downhill checkout> <Godot checkout>
import fs from 'node:fs';
import path from 'node:path';
import {makeConverter} from './convert-glb.mjs';
const [source,out]=process.argv.slice(2);
const {transcode}=await makeConverter(source);
const variants=new Set(('astronaut family-sedan suv city-bicycle car-ferry speedboat harbour-office noodle-shop corner-shop-block village-shop village-house red-cottage timber-frame-house korean-villa-block mixed-tenant-block apartment-block town-hall office-tower parking-garage public-housing-slab pencil-building karaoke-building workshop-building boathouse warehouse abandoned-warehouse supermarket-shell school-building hospital-building fire-station police-station lighthouse church village-church lifeguard-tower stone-wall factory-hall roadside-motel roadside-diner abandoned-fuel-station newsstand-kiosk glass-bus-shelter city-street-lamp park-bench black-steel-street-bollard street-food-stall-cart salvaged-van delivery-van panel-van utility-pickup pickup-truck city-motorcycle olive-tree').split(' '));
const dst=path.join(out,'assets/model_hd');
fs.mkdirSync(dst,{recursive:true});
const data={};
const coverage=new Map();
const written=new Set();
function glb(file){
 const bytes=fs.readFileSync(file), n=bytes.readUInt32LE(12);
 const j=JSON.parse(bytes.subarray(20,20+n));
 return {j,images:(j.images||[]).map(i=>{
   const v=j.bufferViews[i.bufferView],off=28+n+(v.byteOffset||0);
   const raw=bytes.subarray(off,off+v.byteLength);
   const size=raw[0]===0xab?[raw.readUInt32LE(20),raw.readUInt32LE(24)]:raw[0]===137?[raw.readUInt32BE(16),raw.readUInt32BE(20)]:null;
   return {name:i.name,raw,size};
 })};
}
function signature(g){
 return JSON.stringify([(g.j.materials||[]).map(m=>m.name),g.images.map(i=>i.name),
    g.j.meshes.map(m=>m.primitives.map(p=>[p.material,g.j.accessors[p.attributes.POSITION].count]))]);
}
// A Lod suffix marks an otherwise-identical map. Never normalize numbered
// packed atlases (e.g. cottage0 vs cottage2), which may use different UVs.
function family(name){return name.replace(/_lod[012](?=_|$)/ig,'');}
function area(o){return o?.size?o.size[0]*o.size[1]:0;}
for(const dir of ['assets','assets/world','marine_assets']){
 for(const slug of variants){
  const file=path.join(out,dir,slug+'.glb');
  if(!fs.existsSync(file))continue;
  const root=path.join(source,'public/tevy/models',slug);
  if(!fs.existsSync(root))continue;
  const versions=fs.readdirSync(root).filter(v=>/^v\d+$/.test(v)).sort((a,b)=>+b.slice(1)-+a.slice(1));
  const local=glb(file);
  let familyFiles=[], same;
  for(const version of versions){
   familyFiles=[0,1,2].map(i=>path.join(root,version,'lod'+i+'.glb')).filter(p=>fs.existsSync(p)).map(glb);
   same=familyFiles.find(v=>signature(local)===signature(v));
   if(same)break;
  }
  if(!same)continue;
  let count=0;
  for(const texture of local.images){
   if(!texture.name||!texture.size)continue;
   const base=path.join(dir,slug+'_'+texture.name+'.png');
   if(!fs.existsSync(path.join(out,base)))continue;
   const compatible=familyFiles.flatMap(f=>f.images).filter(i=>i.name&&i.size&&family(i.name)===family(texture.name)&&i.size[0]*texture.size[1]===i.size[1]*texture.size[0]);
   compatible.sort((a,b)=>area(b)-area(a));
   const best=compatible[0];
   if(!best||area(best)<=area(texture)||Math.max(...best.size)>2048)continue;
   const relative='assets/model_hd/'+slug+'_'+best.name+'.png';
   if(!written.has(relative)){
    const asset=path.join(out,relative);
    fs.writeFileSync(asset,best.raw[0]===0xab?transcode(best.raw,2048):best.raw);
    // Set explicit mipmaps and GPU compression for reusable streaming textures.
    const normal=/(?:normal|nrm)/i.test(best.name);
    if(!fs.existsSync(asset+'.import'))fs.writeFileSync(asset+'.import','[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\ncompress/mode=2\ncompress/high_quality='+(Math.max(...best.size)===2048 && /color|paint|col1/.test(best.name))+'\ncompress/normal_map='+(normal?1:0)+'\nmipmaps/generate=true\ndetect_3d/compress_to=0\n');
    written.add(relative);
   }
   data['res://'+base]='res://'+relative;
   count++;
  }
  if(count)coverage.set(slug,(coverage.get(slug)||0)+count);
 }
}
fs.writeFileSync(path.join(out,'data/model-textures-hd.json'),JSON.stringify(data,null,2)+'\n');
console.log('models:',coverage.size,'bindings:',Object.keys(data).length,'unique maps:',written.size);
console.log([...coverage].map(([k,v])=>k+' '+v).join('\n'));
