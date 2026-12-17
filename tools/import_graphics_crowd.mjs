import {createHash} from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import {makeConverter} from './convert-glb.mjs';
const checkout=process.argv[2];
if(!checkout)throw Error('Pass the local Downhill checkout.');
const out='assets/graphics-crowd';
fs.mkdirSync(out,{recursive:true});
const {convert}=await makeConverter(checkout);
const sha=b=>createHash('sha256').update(b).digest('hex');
const data={};
for(const name of ['casual-walker','hiker','dog-walker','road-worker']){
 const file=path.join(checkout,'public','tevy','models',name,'v1','lod2.glb');
 const payload=convert(file,256);
 fs.writeFileSync(path.join(out,name+'-lod2.glb'),payload);
 data[name]={origin:'https://tevy.dev/models/'+name,version:'v1',lod:2,license:'CC0-1.0',source_sha256:sha(fs.readFileSync(file)),converted_sha256:sha(payload)};
}
fs.writeFileSync(path.join(out,'ORIGIN.json'),JSON.stringify(data,null,2)+'\n');
