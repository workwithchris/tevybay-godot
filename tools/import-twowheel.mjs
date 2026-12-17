import {createHash} from 'node:crypto';
import {execFileSync} from 'node:child_process';
import {mkdtempSync, readFileSync, rmSync, writeFileSync} from 'node:fs';
import {homedir, tmpdir} from 'node:os';
import {join} from 'node:path';
import {fileURLToPath} from 'node:url';
import {makeConverter} from './convert-glb.mjs';

// Usage: node tools/import-twowheel.mjs [path-to-Downhill-web-checkout]
// This rebuilds only the four pinned Tevy LOD1 two-wheel models.
const root=fileURLToPath(new URL('../',import.meta.url));
const source=process.argv[2]??join(homedir(),'Desktop','downhill');
const specs=JSON.parse(readFileSync(join(root,'data','twowheel-assets.json'),'utf8')).vehicles;
const {convert}=await makeConverter(source);
const temp=mkdtempSync(join(tmpdir(),'tevy-twowheel-'));
try {
  for(const [slug,spec] of Object.entries(specs)){
    const expected='https://tevy.dev/models/'+slug+'/v'+spec.version+'/lod'+spec.lod+'.glb';
    if(!/^[a-z0-9-]+$/.test(slug)||spec.source!==expected||spec.license!=='CC0-1.0') throw Error(slug+': unexpected source or license');
    const path=join(temp,slug+'.glb');
    execFileSync('/usr/bin/curl',['-fsSL','--retry','2','--max-time','25',expected,'-o',path]);
    const hash=createHash('sha256').update(readFileSync(path)).digest('hex');
    if(hash!==spec.sha256) throw Error(slug+': source checksum mismatch');
    const native=convert(path,1024);
    writeFileSync(join(temp,slug+'-native.glb'),native);
    console.log(slug,native.length);
  }
  for(const slug of Object.keys(specs)){
    writeFileSync(join(root,'assets','twowheel',slug+'.glb'),readFileSync(join(temp,slug+'-native.glb')));
  }
}finally{
  rmSync(temp,{recursive:true,force:true});
}
