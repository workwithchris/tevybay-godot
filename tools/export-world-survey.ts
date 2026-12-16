import fs from 'node:fs';
import {LANDMASSES,MINIMAP_ROADS,MARINA_DOCKS,BRIDGES} from 'source/world/roadGraph';
import {townPoint,traceTown} from 'source/world/townGeography';

const dest=process.argv[2];
const compact=(p:{x:number;z:number})=>[Math.round(p.x*10)/10,Math.round(p.z*10)/10];
const islands=LANDMASSES.map(l=>({id:l.id,name:l.name,outline:l.points.map(compact)}));
const roads=MINIMAP_ROADS.map(r=>({name:r.name??'',width:r.width,arterial:r.isArterial,points:r.points.map(compact)}));
const bridges=BRIDGES.map(b=>traceTown({x:b.x0,z:b.z},{x:b.x3,z:b.z},8).map(compact));
const docks=MARINA_DOCKS.map(d=>({id:d.id,point:compact(d.point(2))}));
const s=JSON.parse(fs.readFileSync(dest+'/sunport.json','utf8'));
const bounds=[s.bounds[0]+s.origin[0],s.bounds[1]+s.origin[1],s.bounds[2]+s.origin[0],s.bounds[3]+s.origin[1]];
fs.writeFileSync(dest+'/world-survey.json',JSON.stringify({islands,roads,bridges,docks,bounds}));
console.log(`Regional chart: ${islands.length} landmasses, ${roads.length} source roads, ${docks.length} marinas, ${bridges.length} bridges`);
