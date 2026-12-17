import { createHash } from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { makeConverter } from './convert-glb.mjs';
const source=process.argv[2];
if(!source)throw Error('Pass the local Downhill checkout to read its pinned Tevy asset.');
const input=path.join(source,'public/tevy/models/casual-walker/v1/lod0.glb');
const target='assets/graphics-human/casual-walker-lod0.glb';
const sha=file=>createHash('sha256').update(fs.readFileSync(file)).digest('hex');
const { convert }=await makeConverter(source);
fs.mkdirSync(path.dirname(target),{recursive:true});
fs.writeFileSync(target,convert(input,2048));
fs.writeFileSync(path.join(path.dirname(target),'ORIGIN.json'),JSON.stringify({
  origin:'https://tevy.dev/models/casual-walker',version:'v1',license:'CC0-1.0',
  lod:0,source_sha256:sha(input),converted_sha256:sha(target),
  shipping_use:'QA only; original astronaut remains default'
},null,2)+'\n');
console.log('Imported the locally cached CC0 Tevy Casual Walker LOD0.');
