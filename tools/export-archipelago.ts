import fs from 'node:fs';
import path from 'node:path';
import assert from 'node:assert/strict';
import {fetchTevyCatalogs,selectWorldPalette} from 'source/assets/catalog';
import type {CatalogModel} from 'source/assets/types';
import {generateWorldPlan} from 'source/world/cityLayout';
import {islandMesh,islandBeachMesh,landHeightAt} from 'source/world/terrainHeight';
import {LANDMASSES,BRIDGES,MARINA_DOCKS,MARINA_PIER,LANDING_POINTS,isSurveyAsphalt,isSurveySidewalk,getSurveyDistrictAt,OCEAN_WATER_Y} from 'source/world/roadGraph';
import {roadPaint} from 'source/world/permanentTerrain';
import {townPoint} from 'source/world/townGeography';
import {makeConverter} from './convert-glb.mjs';

const [src,out,raw]=process.argv.slice(2);
assert(src&&out&&raw);
const ox=-60, oz=400, unit=100, r=(x:number)=>Math.round(x*1000)/1000;
type Point=readonly [number,number];type Three=readonly [number,number,number];
type Geo={v:number[];i:number[];lookup:Map<number,number>};
type Sector={x:number;z:number;mesh:Record<number,Geo>;props:unknown[];paint:number[][]};
const sectors=new Map<string,Sector>(),missing=new Set<string>(), cache=new Map<string,string>();
function sector(x:number,z:number){
 const cx=Math.floor(x/unit),cz=Math.floor(z/unit),id=`${cx}_${cz}`;
 let s=sectors.get(id);
 if(!s){s={x:cx,z:cz,mesh:{},props:[],paint:[]};sectors.set(id,s);}
 return s;
}
function triangle(arr:number[],s:Sector,t:number,idx:Three){
 const g=s.mesh[t]??={v:[],i:[],lookup:new Map()};
 for(const original of [idx[0],idx[2],idx[1]]){ // Godot is clockwise.
  let promoted=g.lookup.get(original);
  if(promoted===undefined){
   promoted=g.v.length/3;
   g.lookup.set(original,promoted);
   g.v.push(r(arr[3*original]-ox-s.x*unit),r(arr[3*original+1]),r(arr[3*original+2]-oz-s.z*unit));
  }
  g.i.push(promoted);
 }
}
for(const land of LANDMASSES){
 for(const existing of sectors.values()) for(const mesh of Object.values(existing.mesh))mesh.lookup.clear();
 const {vertices,tiles}=islandMesh(land.id);
 for(const t of tiles){
  const {x,z}=t;
  const cx=(vertices[t.a*3]+vertices[t.b*3]+vertices[t.c*3])/3-ox,cz=(vertices[t.a*3+2]+vertices[t.b*3+2]+vertices[t.c*3+2])/3-oz;
  const terrain=isSurveyAsphalt(x,z)?0:isSurveySidewalk(x,z)?1:getSurveyDistrictAt(x,z).id==='harbour'?2:3;
  triangle(vertices,sector(cx,cz),terrain,[t.a,t.b,t.c]);
 }
 const beach=islandBeachMesh(land.id);
 for(let k=0;k<beach.faces.length;k+=3){
  const [a,b,c]=beach.faces.slice(k,k+3),u=beach.vertices;
  triangle(u,sector((u[3*a]+u[3*b]+u[3*c])/3-ox,(u[3*a+2]+u[3*b+2]+u[3*c+2])/3-oz),4,[a,b,c]);
 }
}
const orig=globalThis.fetch;
globalThis.fetch=async()=>new Response(new Uint8Array(fs.readFileSync(path.join(src,'public/tevy/catalog.bin'))));
const catalog=await fetchTevyCatalogs().finally(()=>{globalThis.fetch=orig;});
console.table=()=>{};
const plan=generateWorldPlan(selectWorldPalette(catalog),catalog.models);
const {convert,transcode}=await makeConverter(src);
for(const slug of ['meadow-ground','lake-sand']){
 const file=path.join(src,'public/tevy/materials',slug,'v1','color-1k.ktx2');
 if(fs.existsSync(file))fs.writeFileSync(path.join(out,'assets',slug+'.png'),transcode(fs.readFileSync(file),512));
}
function asset(m:CatalogModel):string|null{
 if(cache.has(m.slug))return cache.get(m.slug)!;
 const prefer=fs.existsSync(path.join(out,'assets',m.slug+'.glb'))?'assets':'assets/world';
 const relative=prefer+'/'+m.slug+'.glb';
 if(fs.existsSync(path.join(out,relative))){cache.set(m.slug,'res://'+relative);return cache.get(m.slug)!;}
 if(missing.has(m.slug))return null;
 const disk=(p:string)=>path.join(src,'public',new URL(p,'https://tevy.dev').pathname.replace(/^\//,''));
 const directory=path.join(src,'public/tevy/models',m.slug);
 let dirs:string[]=[];
 if(fs.existsSync(directory))dirs=fs.readdirSync(directory).filter(v=>/^v\d+$/.test(v)).sort((a,b)=>+b.slice(1)-+a.slice(1));
 const candidates=m.files.slice().sort((a,b)=>b.lod-a.lod).map(f=>disk(f.path)).concat(dirs.flatMap(d=>[2,1,0].map(i=>path.join(directory,d,`lod${i}.glb`))));
 const file=candidates.find(f=>fs.existsSync(f));
 if(!file){missing.add(m.slug);return null;}
 const dest=path.join(out,relative);
 try{fs.writeFileSync(dest,file.includes('/tevy/models/')?convert(file,384):fs.readFileSync(file));}
 catch(e){console.warn('Skipped',m.slug,String(e).slice(0,110));missing.add(m.slug);return null;}
 cache.set(m.slug,'res://'+relative);return cache.get(m.slug)!;
}
let props=0;
for(const row of plan.chunks)for(const chunk of row)for(const p of chunk.staticPlacements){
 const a=asset(p.model);
 if(!a)continue;
 sector(p.x-ox,p.z-oz).props.push([p.id,a,r(p.x-ox),r(p.y),r(p.z-oz),r(p.rotY),p.collider,p.walkIn??false,p.model.category,p.foundation??null]);
 props++;
}
for(const p of roadPaint()){
 const a=townPoint(p.x-p.w/2,p.z-p.d/2),b=townPoint(p.x+p.w/2,p.z-p.d/2),c=townPoint(p.x-p.w/2,p.z+p.d/2),d=townPoint(p.x+p.w/2,p.z+p.d/2);
 const points=[a,b,c,d].map(q=>[r(q.x-ox),r((landHeightAt(q.x,q.z)??0)+(p.lift??.04)),r(q.z-oz)]);
 if(!landHeightAt(a.x,a.z)&&landHeightAt(a.x,a.z)===undefined)continue;
 sector(a.x-ox,a.z-oz).paint.push(points.flat());
}
fs.mkdirSync(raw,{recursive:true});
for(const [key,s] of sectors){
 const {x,z,paint,props}=s;
 const mesh=Object.entries(s.mesh).map(([k,{v,i}])=>[Number(k),v,i]);
 fs.writeFileSync(path.join(raw,key+'.json'),JSON.stringify({x,z,mesh,paint,props}));
}
const docks=MARINA_DOCKS.map(d=>{
 const point=(m:number)=>{const p=d.point(m);return [r(p.x-ox),r(p.z-oz)];};
 return {id:d.id,start:point(MARINA_PIER.rampStart),deck:point(MARINA_PIER.deckStart),end:point(MARINA_PIER.deckEnd),top:MARINA_PIER.top,width:MARINA_PIER.halfWidth*2};
});
const s=JSON.parse(fs.readFileSync(path.join(out,'data/sunport.json'),'utf8'));
const streetLamps = [...sectors.keys()].sort().flatMap(key =>
 (sectors.get(key)!.props as Array<[string,string,number,number,number,number]>)
   .filter(row => row[1] === 'res://assets/city-street-lamp.glb')
   .map(row => row.slice(2,6)));
fs.writeFileSync(path.join(out,'data','street-lamps.json'),JSON.stringify(streetLamps)+'\n');
const result={keys:[...sectors.keys()].sort(),origin:[ox,oz],unit,sea:OCEAN_WATER_Y,docks,bridges:BRIDGES.map(b=>({...b,x0:b.x0-ox,x1:b.x1-ox,x2:b.x2-ox,x3:b.x3-ox,z:b.z-oz})),
 pois:s.pois.concat(LANDING_POINTS.map(p=>[p.name,r(p.x-ox),r(p.z-oz)])),props,unique:cache.size,missing:[...missing].sort(),
 shores:LANDMASSES.map(a=>[a.id,a.points.map(({x,z})=>[r(x-ox),r(z-oz)])])};
fs.writeFileSync(path.join(out,'data/archipelago.json'),JSON.stringify(result));
console.log(JSON.stringify({sectors:sectors.size,islands:LANDMASSES.length,props,unique:cache.size,missing:missing.size,docks:docks.length}));
