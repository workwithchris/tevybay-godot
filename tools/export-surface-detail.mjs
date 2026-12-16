import fs from 'node:fs';
import path from 'node:path';
import {makeConverter} from './convert-glb.mjs';
const [src,out]=process.argv.slice(2);
const {transcode}=await makeConverter(src);
for(const slug of ['asphalt','paving-slabs','cobblestone']){
 for(const kind of ['normal','orm']){
  const file=path.join(src,'public/tevy/materials',slug,'v1',kind+'-1k.ktx2');
  if(!fs.existsSync(file))throw Error(file);
  fs.writeFileSync(path.join(out,'assets',slug+'-'+kind+'.png'),transcode(fs.readFileSync(file),512));
 }
}
