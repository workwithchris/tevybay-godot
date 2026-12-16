import {makeConverter} from './convert-glb.mjs';
import fs from 'node:fs';
import path from 'node:path';
import {fetchTevyCatalogs,selectWorldPalette} from 'source/assets/catalog';
import {generateWorldPlan} from 'source/world/cityLayout';
import {getLandmassAt,isPointOnAsphalt,isPointOnSidewalk,MARINA_DOCKS,MARINA_PIER,OCEAN_WATER_Y} from 'source/world/roadGraph';
import {landHeightAt} from 'source/world/terrainHeight';
import {roadPaint} from 'source/world/permanentTerrain';
import {SUNPORT_SURVEY} from 'source/world/sunportLayout';
import {AFTER_HOURS_ARRIVAL,AFTER_HOURS_POINT} from 'source/world/sunportAfterHours';

const [src,out]=process.argv.slice(2);
const minX=-270,maxX=402,minZ=250,shoreZ=550,ox=-60,oz=400,step=2;
const round=(v:number)=>Math.round(v*1000)/1000;
const orig=globalThis.fetch;
globalThis.fetch=async()=>new Response(new Uint8Array(fs.readFileSync(path.join(src,'public/tevy/catalog.bin'))));
const catalog=await fetchTevyCatalogs().finally(()=>{globalThis.fetch=orig;});
console.table=()=>{};
const plan=generateWorldPlan(selectWorldPalette(catalog),catalog.models);
const {convert,transcode}=await makeConverter(src);
for(const slug of ['asphalt','paving-slabs','cobblestone']){
 const tex=path.join(src,'public/tevy/materials',slug,'v1/color-1k.ktx2');
 fs.writeFileSync(path.join(out,'assets',slug+'.png'),transcode(fs.readFileSync(tex),512));
}
const assets=new Map<string,string>();
function copyModel(slug:string,lods:number[]){
 if(assets.has(slug))return assets.get(slug);
 const modelRoot=path.join(src,'public/tevy/models',slug);
 const version=fs.existsSync(modelRoot)?fs.readdirSync(modelRoot).filter(v=>/^v[0-9]+$/.test(v)).sort((a,b)=>Number(b.slice(1))-Number(a.slice(1)))[0]:undefined;
 const root=path.join(modelRoot,version||'v1');
 for(const lod of lods){
  const f=path.join(root,`lod${lod}.glb`);
  if(!fs.existsSync(f))continue;
  fs.writeFileSync(path.join(out,'assets',slug+'.glb'),convert(f,slug==='astronaut'||slug==='family-sedan'?1024:384));
  const name='res://assets/'+slug+'.glb';assets.set(slug,name);return name;
 }
 console.warn('Skipped missing/unsupported model:',slug); return null;
}
const props=plan.chunks.flatMap(row=>row.flatMap(chunk=>chunk.staticPlacements))
 .filter(p=>p.x>=minX+3&&p.x<maxX-3&&p.z>=minZ+3&&p.z<shoreZ-3);
const placements=props.flatMap(p=>{
 const asset=copyModel(p.model.slug,p.isHero||Math.hypot(p.x-ox,p.z-oz)<98?[1,2,0]:[2,1,0]);
 return asset?[{id:p.id,asset,p:[round(p.x-ox),round(p.y),round(p.z-oz)],yaw:round(p.rotY),collision:p.collider}]:[];
});
const car=copyModel('family-sedan',[1,0,2]), player=copyModel('astronaut',[0]);
if(!car||!player)throw Error('Required actor GLB missing');
const surface=[];
for(let z=minZ;z<=shoreZ;z+=step) for(let x=minX;x<=maxX;x+=step){
 const y=landHeightAt(x,z),land=y!==undefined;
 surface.push([round(land?y:-2.2),land]);
}
const kinds=[];
for(let z=minZ;z<shoreZ;z+=step)for(let x=minX;x<maxX;x+=step){
 const px=x+step/2,pz=z+step/2;
 kinds.push(!getLandmassAt(px,pz)?3:isPointOnAsphalt(px,pz)?0:isPointOnSidewalk(px,pz)?1:2);
}
const paint=roadPaint().filter(p=>p.x>minX&&p.x<maxX&&p.z>minZ&&p.z<shoreZ).map(p=>[p.x-ox,(landHeightAt(p.x,p.z)??0)+(p.lift??.05),p.z-oz,p.w,p.d]);
const docks=MARINA_DOCKS.filter(d=>['main','east-main','harbour-cargo'].includes(d.id)).map(dock=>{
 const point=(along:number)=>{const p=dock.point(along);return [p.x-ox,p.z-oz];};
 return {id:dock.id,start:point(MARINA_PIER.rampStart),deck:point(MARINA_PIER.deckStart),end:point(MARINA_PIER.deckEnd),top:MARINA_PIER.top,width:MARINA_PIER.halfWidth*2};
});
const pois=[
 ['Food Row',SUNPORT_SURVEY.playerBay],['Working Quay',SUNPORT_SURVEY.worker],
 ['East Marina',{x:60,z:407}],['Cargo Docks',{x:240,z:408}],
 ['Promenade',AFTER_HOURS_ARRIVAL],['Stage Point',AFTER_HOURS_POINT],
].map(([name,p]:any)=>[name,round(p.x-ox),round(p.z-oz)]);
const data={origin:[ox,oz],bounds:[minX-ox,minZ-oz,maxX-ox,shoreZ-oz],step,surface,kinds,paint,placements,car,player,docks,pois,sea:OCEAN_WATER_Y,spawn:[-38-ox,396-oz], finish:[SUNPORT_SURVEY.playerBay.x-ox,SUNPORT_SURVEY.playerBay.z-oz]};
fs.writeFileSync(path.join(out,'data/sunport.json'),JSON.stringify(data));
console.log('Exported',placements.length,'placements,',assets.size,'unique GLBs and',surface.length,'terrain samples');
