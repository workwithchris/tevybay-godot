import {createHash} from 'node:crypto';
import {execFileSync} from 'node:child_process';
import {mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync} from 'node:fs';
import {homedir, tmpdir} from 'node:os';
import {join} from 'node:path';
import {fileURLToPath} from 'node:url';
import {makeConverter} from './convert-glb.mjs';
// Rebuild the same pinned Tevy native LOD1 models, using the local web project's decoder.
const root=fileURLToPath(new URL('../',import.meta.url));
const source=process.argv[2]??join(homedir(),'Desktop','downhill');
const specs=JSON.parse(readFileSync(join(root,'data','fleet_water_assets.json'),'utf8')).vehicles;
const {convert}=await makeConverter(source);
const temp=mkdtempSync(join(tmpdir(),'tevy-fleet-water-'));
try {
  const converted=new Map();
  for(const [slug,spec] of Object.entries(specs)){
    const expected='https://tevy.dev/models/'+slug+'/v'+spec.version+'/lod'+spec.lod+'.glb';
    if(!/^[a-z0-9-]+$/.test(slug)||spec.source!==expected||spec.license!=='CC0-1.0') throw Error(slug+': unexpected source or license');
    const path=join(temp,slug+'.glb');
    execFileSync('/usr/bin/curl',['-fsSL','--retry','2','--max-time','25',expected,'-o',path]);
    const sourceBytes=readFileSync(path);
    const hash=createHash('sha256').update(sourceBytes).digest('hex');
    if(hash!==spec.sha256||sourceBytes.length!==spec.source_bytes) throw Error(slug+': source checksum mismatch');
    const native=convert(path,1024);
    converted.set(slug,native);
  }
  const out=join(root,'assets','fleet_water');
  mkdirSync(out,{recursive:true});
  for(const [slug,native] of converted){
    writeFileSync(join(out,slug+'.glb'),native);
    console.log(slug,native.length);
  }
}finally{
  rmSync(temp,{recursive:true,force:true});
}
