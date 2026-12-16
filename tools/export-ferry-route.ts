import { writeFileSync } from 'node:fs';
import { CAR_FERRY_METRES, CAR_FERRY_PORTS, CAR_FERRY_SECONDS, FERRY_APRON_Y, FERRY_DECK_Y, FERRY_RAMP_ANGLE, FERRY_RAW_DECK_Y, ferryPose } from 'source/world/carFerryRoute';
import { OCEAN_WATER_Y } from 'source/world/roadGraph';
const STOPS=256;
const samples=Array.from({length:STOPS+1},(_,i)=>{
  const pose=ferryPose(i/STOPS);
  return [pose.x,pose.z,pose.yaw];
});
const ports=CAR_FERRY_PORTS.map(p=>({name:p.name.replace(' Car Ferry',''),arrival:[p.arrival.x,p.arrival.z],center:[p.center.x,p.center.z],yaw:p.yaw,normal:[p.nx,p.nz]}));
writeFileSync(process.argv[2],JSON.stringify({ports,samples,sea:OCEAN_WATER_Y,metres:CAR_FERRY_METRES,seconds:CAR_FERRY_SECONDS,deck:FERRY_DECK_Y,rawDeck:FERRY_RAW_DECK_Y,apron:FERRY_APRON_Y,rampAngle:FERRY_RAMP_ANGLE}));
console.log('Exported the original',Math.round(CAR_FERRY_METRES),'m Sunport–Palm route with',samples.length,'samples.');
