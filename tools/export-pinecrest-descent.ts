import fs from 'node:fs';
import path from 'node:path';
import {PINECREST_TRIAL,PINECREST_LOANER,GHOST_VERSION} from 'source/gameplay/pinecrest';
import {descentAtmosphere,NIGHT_DESCENT_NAME} from 'source/gameplay/pinecrestNight';
const [out]=process.argv.slice(2);
const {name,grid,start,points,limit}=PINECREST_TRIAL;
const meta={name,nightName:NIGHT_DESCENT_NAME,limit,grid:[grid.x,grid.z],start:[start.x,start.z,start.rotY],
 gates:points.map(p=>[p.x,p.z,p.name]),loaner:PINECREST_LOANER,ghostVersion:GHOST_VERSION,
 // MissionSystem's original Pinecrest-specific checks and payout values.
 radii:{grid:15,gate:9,replay:44},replayWindow:85,payouts:{day:350,night:425},
 weatherStep:.25,weather:Array.from({length:101},(_,i)=>descentAtmosphere(.25*i))};
fs.writeFileSync(path.join(out,'data/pinecrest-descent.json'),JSON.stringify(meta,null,2)+'\n');
