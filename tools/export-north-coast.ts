import fs from 'node:fs';
import path from 'node:path';
import {makeConverter} from './convert-glb.mjs';
import {fetchTevyCatalogs,selectWorldPalette} from 'source/assets/catalog';
import {generateWorldPlan} from 'source/world/cityLayout';
import {COAST_RUN,COAST_STAGE_ORDER,northBoatBoard,northBoatFinish} from 'source/gameplay/northCoastRun';

const [src,out]=process.argv.slice(2);
const pin=new Uint8Array(fs.readFileSync(path.join(src,'public/tevy/catalog.bin')));
globalThis.fetch=async()=>new Response(pin);
console.table=()=>{};
const catalog=await fetchTevyCatalogs();
const plan=generateWorldPlan(selectWorldPalette(catalog),catalog.models);
const pad=(id:string)=>plan.airfields.find(a=>a.id===id);
const point=(p:{x:number;z:number;y?:number;name?:string})=>p.y===undefined?[p.x,p.z,p.name??'']:[p.x,p.z,p.name??'',p.y];
const airStart=pad(COAST_RUN.airId), airFinish=pad(COAST_RUN.arrivalAirId);
const sites={start:point(COAST_RUN.start),pickup:point(COAST_RUN.pickup),quarry:point(COAST_RUN.quarry),pine:point(COAST_RUN.pine),transfer:point(COAST_RUN.transfer),choose:point(COAST_RUN.choose),deliver:point(COAST_RUN.delivery),garage:point(COAST_RUN.garage),
  boat_board:point(northBoatBoard),boat_cross:point(COAST_RUN.waterGate),boat_arrive:point(northBoatFinish),
  helicopter_cross:point(COAST_RUN.airGate),
  ...(airStart&&airFinish?{helicopter_board:point({x:airStart.x,z:airStart.z,name:'Board at North Head Flight Pad'}),helicopter_arrive:point(airFinish)}:{})};
const rides:Record<string,unknown>={};
const {convert}=await makeConverter(src);
const keys={land:COAST_RUN.truck,boat:COAST_RUN.boat,helicopter:COAST_RUN.helicopter};
for(const [kind,id] of Object.entries(keys)){
 const v=plan.vehicleSpawns.find(r=>r.id===id);
 if(!v)continue;
 let asset='';
 const root=path.join(src,'public/tevy/models',v.model.slug);
 if(fs.existsSync(root)){
  for(const version of fs.readdirSync(root).sort().reverse()){
   const f=(kind==='land'?[1,2,0]:[0,1,2]).map(l=>path.join(root,version,'lod'+l+'.glb')).find(f=>fs.existsSync(f));
   if(!f)continue;
   const filename=v.model.slug+'.glb';
   const folder=path.join(out,'assets/north-coast');
   fs.mkdirSync(folder,{recursive:true});
   fs.writeFileSync(path.join(folder,filename),convert(f,kind==='land'?384:512));
   asset='res://assets/north-coast/'+filename;break;
  }
 }
 rides[kind]={id,asset,slug:v.model.slug,point:[v.x,v.z,v.y],yaw:v.rotY,size:[v.model.dimensions.x,v.model.dimensions.y,v.model.dimensions.z]};
}
if(!rides.land||!rides.boat)throw Error('North Coast source rides unavailable');
fs.writeFileSync(path.join(out,'data/north-coast-run.json'),JSON.stringify({sites,rides,awards:COAST_RUN.awards,order:COAST_STAGE_ORDER},null,2)+'\n');
console.log('North Coast export:',Object.keys(sites).length,'waypoints;',Object.keys(rides).length,'authored rides');
