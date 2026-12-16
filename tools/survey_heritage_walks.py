"""Basantapur authored walking lines re-seated on the native terrain."""
import json, math, re, sys
from pathlib import Path
import check_city_lots as city

city.raw=Path(sys.argv[1])
source=Path(sys.argv[2]).read_text()
def rows(body):
    return [(float(a),float(b)) for a,b in re.findall(r"\[(-?\d+(?:\.\d+)?),(-?\d+(?:\.\d+)?)\]",body)]
def direct(name):
    start=source.index('export const '+ name +' =')
    return rows(source[start:source.index('] as const;',start)])
start=source.index('export const BASANTAPUR_WALKS=')
extra=source[start:source.index('] as const;',start)]
paths=[direct('BASANTAPUR_WEST_WALK'),direct('BASANTAPUR_LOOKOUT_WALK')]
paths.extend(rows(line) for line in extra.splitlines() if line.strip().startswith('[['))
data={}
gaps=0
for way in paths:
    for (ax,az),(bx,bz) in zip(way,way[1:]):
        ax,az=874-az,-470.5+ax
        bx,bz=874-bz,-470.5+bx
        dist=math.hypot(bx-ax,bz-az)
        count=math.ceil(dist)
        left,right=-(bz-az)*.8/dist,(bx-ax)*.8/dist
        def vert(t,k):
            x,z=ax+(bx-ax)*t+left*k,az+(bz-az)*t+right*k
            ground=city.surface(x,z)
            return [round(x,4),round(max(y for y,_ in ground)+.021,4),round(z,4)] if ground else None
        for i in range(count):
            a,b,c,d=vert(i/count,-1),vert(i/count,1),vert((i+1)/count,-1),vert((i+1)/count,1)
            if any(v is None or v[1]<.25 for v in [a,b,c,d]):
                gaps+=1;continue
            x,z=sum(v[0] for v in [a,b,c,d])/4,sum(v[2] for v in [a,b,c,d])/4
            save=data.setdefault(f'{math.floor(x/100)}_{math.floor(z/100)}',[])
            save.extend([a,c,b,c,d,b])
Path('data/heritage-walk-sectors.json').write_text(json.dumps(data,separators=(',',':'))+'\n')
print('HERITAGE WALK MESH',sum(len(s)//6 for s in data.values()),'walk quads,',gaps,'samples excluded')
