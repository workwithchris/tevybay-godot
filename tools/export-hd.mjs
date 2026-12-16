// Full-detail copies of models for scenes that are seen up close.
// Reads lod0 (falling back to lod1, lod2) from the web build and keeps textures
// up to 2048 px, writing assets/hd/<slug>.glb. The shipping assets/ copies
// (lod2, 384 px) are left as they are for the main game.
// Usage: node tools/export-hd.mjs <likegta root> <godot root> <slug> [slug...]
import fs from 'node:fs';
import path from 'node:path';
import {makeConverter} from './convert-glb.mjs';

const [src,out,...slugs]=process.argv.slice(2);
const {convert}=await makeConverter(src);
fs.mkdirSync(path.join(out,'assets/hd'),{recursive:true});
for(const slug of slugs){
 const root=path.join(src,'public/tevy/models',slug);
 if(!fs.existsSync(root)){console.warn('missing',slug);continue;}
 const version=fs.readdirSync(root).filter(v=>/^v\d+$/.test(v)).sort((a,b)=>+b.slice(1)-+a.slice(1))[0];
 const file=[0,1,2].map(i=>path.join(root,version,`lod${i}.glb`)).find(f=>fs.existsSync(f));
 if(!file){console.warn('no lod',slug);continue;}
 try{
  const bytes=convert(file,2048);
  fs.writeFileSync(path.join(out,'assets/hd',slug+'.glb'),bytes);
  console.log(slug,path.basename(file),(bytes.length/1048576).toFixed(1)+' MB');
 }catch(e){console.warn('failed',slug,String(e).slice(0,120));}
}
