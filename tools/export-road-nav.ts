import fs from 'node:fs';
import {ROAD_LINES,BRIDGES,bridgeHeightAt,getLandmassAt} from 'source/world/roadGraph';
import {townPoint} from 'source/world/townGeography';
const origin=[-60,400];
const roads=[...ROAD_LINES,...BRIDGES.map(b=>({axis:'z' as const,pos:b.z,minRange:b.x0,maxRange:b.x3}))];
const ids=new Map<string,number>(), nodes:number[][]=[], edges:number[][]=[], members=new Set<string>();
function vertex(x:number,z:number){
 const key=x.toFixed(3)+','+z.toFixed(3);
 let id=ids.get(key);
 if(id!==undefined)return id;
 id=nodes.length;ids.set(key,id);
 const p=townPoint(x,z);
 nodes.push([Math.round((p.x-origin[0])*1000)/1000,Math.round((p.z-origin[1])*1000)/1000]);return id;
}
for(const road of roads){
 const cut=new Set([road.minRange,road.maxRange]);
 for(const next of roads){
  if(next.axis!==road.axis&&next.pos>=road.minRange&&next.pos<=road.maxRange&&road.pos>=next.minRange&&road.pos<=next.maxRange)cut.add(next.pos);
  if(next.axis===road.axis&&next.pos===road.pos)for(const p of [next.minRange,next.maxRange])if(p>road.minRange&&p<road.maxRange)cut.add(p);
 }
 const parts=[...cut].sort((a,b)=>a-b);
 for(let i=1;i<parts.length;i++){
  const a=parts[i-1],b=parts[i],count=Math.ceil((b-a)/9);
  let prior=-1;
  for(let j=0;j<=count;j++){
   const at=a+(b-a)*j/count;
   const x=road.axis==='x'?road.pos:at,z=road.axis==='x'?at:road.pos;
   const q=townPoint(x,z);
   if(!getLandmassAt(q.x,q.z)&&bridgeHeightAt(q.x,q.z)===null){prior=-1;continue;}
   const v=vertex(x,z);
   if(prior>=0){
    const k=[prior,v].sort((a,b)=>a-b).join(',');
    if(!members.has(k)){members.add(k);edges.push([prior,v]);}
   }
   prior=v;
  }
 }
}
fs.writeFileSync(process.argv[2],JSON.stringify({nodes,edges}));
console.log(`${nodes.length} road points, ${edges.length} links`);
