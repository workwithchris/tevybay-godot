import fs from 'node:fs';
import path from 'node:path';
import {makeConverter} from './convert-glb.mjs';
import {fetchTevyCatalogs,selectWorldPalette} from 'source/assets/catalog';
import {generateWorldPlan} from 'source/world/cityLayout';
import {CITY_SIGNAL_JUNCTIONS} from 'source/world/citySignalPlan';
import {townPoint} from 'source/world/townGeography';

const [src,out]=process.argv.slice(2);
const pin=new Uint8Array(fs.readFileSync(path.join(src,'public/tevy/catalog.bin')));
globalThis.fetch=async()=>new Response(pin);
console.table=()=>{};
const catalog=await fetchTevyCatalogs();
const plan=generateWorldPlan(selectWorldPalette(catalog),catalog.models);
const available=new Map<string,string>();
const {convert}=await makeConverter(src);
fs.mkdirSync(path.join(out,'assets/traffic'),{recursive:true});
for(const slug of ['city-bus','delivery-van','hatchback','pickup-truck','city-taxi','suv']){
 const root=path.join(src,'public/tevy/models',slug);
 if(!fs.existsSync(root))continue;
 for(const version of fs.readdirSync(root).sort().reverse()){
  const f=[2,1,0].map(l=>path.join(root,version,'lod'+l+'.glb')).find(f=>fs.existsSync(f));
  if(!f)continue;
  fs.writeFileSync(path.join(out,'assets/traffic',slug+'.glb'),convert(f,256));
  available.set(slug,'res://assets/traffic/'+slug+'.glb');
  break;
 }
}
const round=(v:number)=>Math.round(v*1000)/1000;
const point=(p:{x:number;z:number})=>[round(p.x),round(p.z)];
const vehicles=plan.vehicleSpawns.filter(v=>v.isTraffic&&!v.aircraft&&!v.marine&&v.trafficWaypoints&&v.trafficWaypoints.length>2).map(v=>{
 const asset=available.get(v.model.slug);
 const dimensions=asset?v.model.dimensions:{x:2.1,y:1.4,z:4.9};
 return {id:v.id,asset:asset??'res://assets/family-sedan.glb',dimensions:[dimensions.x,dimensions.y,dimensions.z],spawn:point(v),cruise:v.cruiseSpeed??12,path:v.trafficWaypoints!.map(point),stop:v.serviceStop?{position:point(v.serviceStop),dwell:v.serviceStop.dwell}:null};
});
// Native-only Food Row pull-in: keep the loading stop off the footpath.
const marketVan=vehicles.find(v=>v.id==='sunport-market-van');
if(marketVan){
 marketVan.path.splice(4,4,[-64.5,392.0],[-68,386.6],[-74,386.6],[-80.5,392.6]);
 marketVan.stop={position:[-68,386.6],dwell:7,reach:.90} as typeof marketVan.stop;
}
const signals=CITY_SIGNAL_JUNCTIONS.map(([x,z])=>point(townPoint(x,z)));
fs.writeFileSync(path.join(out,'data/ambient-traffic.json'),JSON.stringify({vehicles,signals}));
console.log('Traffic export:',vehicles.length,'original road routes;',signals.length,'surveyed signal junctions;',available.size,'additional Tevy road models');
