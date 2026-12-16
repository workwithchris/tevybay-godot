import fs from 'node:fs';
import path from 'node:path';
import {makeConverter} from './convert-glb.mjs';
import {fetchTevyCatalogs,selectWorldPalette} from 'source/assets/catalog';
import {generateWorldPlan} from 'source/world/cityLayout';
import {makeStreetPedestrians} from 'source/world/pedestrianRoutes';
import {CITY_SIGNAL_JUNCTIONS} from 'source/world/citySignalPlan';
import {townPoint} from 'source/world/townGeography';

const [src,out]=process.argv.slice(2);
const pin=new Uint8Array(fs.readFileSync(path.join(src,'public/tevy/catalog.bin')));
globalThis.fetch=async()=>new Response(pin);
console.table=()=>{};
const catalog=await fetchTevyCatalogs();
const palette=selectWorldPalette(catalog);
const plan=generateWorldPlan(palette,catalog.models);
const {convert}=await makeConverter(src);
const available=new Map<string,string>();
fs.mkdirSync(path.join(out,'assets/pedestrians'),{recursive:true});
for(const slug of ['casual-walker','hiker','road-worker','dog-walker']){
 const root=path.join(src,'public/tevy/models',slug);
 if(!fs.existsSync(root))continue;
 for(const version of fs.readdirSync(root).sort().reverse()){
  const f=[1,2,0].map(l=>path.join(root,version,'lod'+l+'.glb')).find(f=>fs.existsSync(f));
  if(!f)continue;
  fs.writeFileSync(path.join(out,'assets/pedestrians',slug+'.glb'),convert(f,384));
  available.set(slug,'res://assets/pedestrians/'+slug+'.glb');
  break;
 }
}
if(!available.has('casual-walker'))throw Error('Missing compatible Tevy walker');
const point=(p:{x:number;z:number})=>[Math.round(p.x*1000)/1000,Math.round(p.z*1000)/1000];
const people=[...plan.npcSpawns,...makeStreetPedestrians(palette.people)].filter(p=>!p.armed&&p.waypoints.length&&p.model.slug!=='cyclist').map(p=>({
 id:p.id,asset:available.get(p.model.slug)??available.get('casual-walker'),
 points:p.waypoints.map(point),speed:p.speed||1.45,
 crossing:p.kind==='crossing',facing:p.facing??0,
 pauseAt:p.life?.pauseAt??-1,hours:p.life?.hours??[0,24]
}));
const signals=CITY_SIGNAL_JUNCTIONS.map(([x,z])=>point(townPoint(x,z)));
fs.writeFileSync(path.join(out,'data/ambient-people.json'),JSON.stringify({people,signals}));
console.log('People export:',people.length,'non-combat routes;',people.filter(p=>p.crossing).length,'crossing routes;',available.size,'original animated Tevy models');
