"""Bake small near-ground improvements, leaving original transit surfaces untouched."""
import json, math, sys
from pathlib import Path
import check_city_lots as city

city.raw=Path(sys.argv[1])
# Corner clipping keeps the additions away from public road and sidewalk lanes.
sites=[
 ("saltwick-turnout",-266,-249,382,398),
 ("ironhaven-freight",215,243,414,431),
 ("ironhaven-handover",217,228,372,384),
 ("basantapur-brick",822,854,-566,-536),
 ("basantapur-brick",841,866,-499,-477),
]
result={}
for name,x0,x1,z0,z1 in sites:
    for x in range(x0,x1):
        for z in range(z0,z1):
            edge=min(x-x0,x1-1-x,z-z0,z1-1-z)
            corners=[(x,z),(x+1,z),(x,z+1),(x+1,z+1),(x+.5,z+.5)]
            if name!="basantapur-brick" and edge==0 and (x+z)%5==0: continue
            samples=[city.surface(px,pz) for px,pz in corners]
            if any(not s or any(m in (0,1,4) for _,m in s) for s in samples):continue
            levels=[max(y for y,_ in s) for s in samples]
            if min(levels)<.35 or max(levels)-min(levels)>.32:continue
            a,b,c,d=[(px,round(y+.040,4),pz) for (px,pz),y in zip(corners[:4],levels)]
            key=f"{math.floor(x/100)}_{math.floor(z/100)}"
            result.setdefault(key,{}).setdefault(name,[]).extend([a,b,c,c,b,d])
dest=Path('data/island-surface-sectors.json')
existing=json.loads(dest.read_text()) if dest.exists() else {}
for key,values in existing.items():
    for kind,points in values.items():
        if kind not in {site[0] for site in sites}:result.setdefault(key,{})[kind]=points
dest.write_text(json.dumps(result,separators=(',',':'))+'\n')
print({k:{m:len(v)//6 for m,v in values.items()} for k,values in result.items()})
