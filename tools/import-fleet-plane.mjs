import {createHash} from 'node:crypto';
import {execFileSync} from 'node:child_process';
import {mkdtempSync, readFileSync, rmSync, writeFileSync, mkdirSync} from 'node:fs';
import {homedir, tmpdir} from 'node:os';
import {join} from 'node:path';
import {fileURLToPath} from 'node:url';
import {makeConverter} from './convert-glb.mjs';

const root=fileURLToPath(new URL('../',import.meta.url));
const spec=JSON.parse(readFileSync(join(root,'data','fleet-plane-asset.json'),'utf8'));
const expected='https://tevy.dev/models/light-aircraft/v1/lod1.glb';
if(spec.source!==expected||spec.license!=='CC0-1.0') throw Error('Unexpected source or license');
const temp=mkdtempSync(join(tmpdir(),'tevy-fleet-plane-'));
try {
  const file=join(temp,'source.glb');
  execFileSync('/usr/bin/curl',['-fsSL','--retry','2','--max-time','25',expected,'-o',file]);
  const buffer=readFileSync(file);
  const hash=createHash('sha256').update(buffer).digest('hex');
  if(hash!==spec.source_sha256||buffer.length!==spec.bytes) throw Error('Asset checksum/size mismatch');
  const {convert}=await makeConverter(process.argv[2]??join(homedir(),'Desktop','downhill'));
  const native=convert(file,1024);
  const dest=join(root,'assets','fleet_plane');
  mkdirSync(dest,{recursive:true});
  writeFileSync(join(dest,'light-aircraft.glb'),native);
  console.log('Verified Tevy LOD1; converted',native.length,'bytes.');
} finally {
  rmSync(temp,{recursive:true,force:true});
}
