"""Rebuild the workshop turnout against native published terrain samples."""
import json,math,sys
from pathlib import Path
import check_city_lots as city
city.raw=Path(sys.argv[1])
# Surveyed service pad stays outside the workshop collider. Thin contact mesh
# follows the surveyed lot instead of lowering an existing road or sidewalk.
names={}
for ix in range(-52*4,-39*4):
 for iz in range(-1237*4,-1224*4):
    x,z=ix/4,iz/4
    px,pz=x+.125,z+.125
    # Long axis leads from the road curb to the workshop; clip the two far corners.
    center=-49.25+(-1227.5-pz)*.47
    width=2.15+max(0,min(1,-1228-pz)*.85)
    if abs(px-center)>width or (pz< -1235 and abs(px-center)>2.4):continue
    corners=[(x,z),(x+.25,z),(x,z+.25),(x+.25,z+.25),(px,pz)]
    heights=[city.surface(a,b) for a,b in corners]
    if any(not h or any(m in (0,1,4) for _,m in h) for h in heights):continue
    ys=[max(y for y,_ in h) for h in heights]
    if max(ys)-min(ys)>.39:continue
    a,b,c,d=[(u,round(y+.031,4),v) for (u,v),y in zip(corners[:4],ys)]
    key=f'{math.floor(px/100)}_{math.floor(pz/100)}'
    names.setdefault(key,{}).setdefault("pinecrest-service",[]).extend([a,b,c,c,b,d])
p=Path('data/island-surface-sectors.json')
surfaces=json.loads(p.read_text())
for key,d in names.items():surfaces.setdefault(key,{}).update(d)
p.write_text(json.dumps(surfaces,separators=(',',':'))+'\n')
print('PINECREST SERVICE SURVEY',sum(len(v['pinecrest-service'])//6 for v in names.values()),'quads, no road or sidewalk duplicated')

# Fill the visual gap below the original workshop's elevated shell; retain its door and pose.
p=Path('data/city-redesign-baked.json')
world=json.loads(p.read_text())
for sector in world.values():
 if 'north-pinecrest-garage' in sector:
    f=sector['north-pinecrest-garage'][9]
    f['depth']=round(f['depth']+1.47-f['top'],4)
    f['top']=1.47
p.write_text(json.dumps(world,indent=2)+'\n')
