import fs from 'node:fs';
import path from 'node:path';
import {makeConverter} from './convert-glb.mjs';

const root=process.argv[2];
if(!root)throw Error('Pass the original Downhill checkout path');
const assets=path.join(root,'public','art','basantapur');
const original=JSON.parse(fs.readFileSync(path.join(assets,'manifest.json'),'utf8'));
const converter=await makeConverter(root);
const output='assets/heritage';
fs.mkdirSync(output,{recursive:true});
const sectors={};
for(const row of original.assets){
  if(row.id==='historic-square-surfaces'||row.id==='square-court-trees')continue; // Old square slabs don't follow the island terrain.
  if(!/^[a-z0-9-]+$/.test(row.id)||row.file!==row.id+'.glb')throw Error('Invalid heritage asset identifier');
  const p=[874,2.4,-470.5];
  const x=p[0]-(row.bounds.min[2]+row.bounds.max[2])/2,z=p[2]+(row.bounds.min[0]+row.bounds.max[0])/2;
  const key=Math.floor(x/100)+'_'+Math.floor(z/100);
  fs.writeFileSync(path.join(output,row.file),converter.convert(path.join(assets,row.file),512));
  (sectors[key]??=[]).push({id:row.id,path:'res://'+output+'/'+row.file,p,collision:row.id==='square-court-trees'?[]:row.colliders});
}
fs.copyFileSync(path.join(assets,'CREDITS.md'),path.join(output,'CREDITS.md'));
fs.writeFileSync('data/heritage-sectors.json',JSON.stringify(sectors)+'\n');
console.log('HERITAGE MODELS',Object.values(sectors).flat().length,'sectors',Object.keys(sectors));
