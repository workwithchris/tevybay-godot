import fs from 'node:fs';
import path from 'node:path';
import {makeConverter} from './convert-glb.mjs';
const root=process.argv[2];
const input=path.join(root,'public','art','basantapur');
const filenames=['tevy-precinct-fig-distance.glb','tevy-precinct-fig.glb','tevy-bamboo-clump-lod2.glb','tevy-tree-fern-lod2.glb','tevy-split-leaf-monstera-lod1.glb'];
const codec=await makeConverter(root);
for(const file of filenames)fs.writeFileSync('assets/heritage/'+file,codec.convert(path.join(input,file),384));
console.log('Imported',filenames.length,'existing Tevy foliage models');
