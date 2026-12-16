"""Lay out only hand-picked Palm street-to-frontage approaches."""
import json
from pathlib import Path
import math,sys
import check_city_lots as city

raw,bounds,source,target=map(Path,sys.argv[1:])
city.raw=raw
bb=json.loads(bounds.read_text())
doc=json.loads(source.read_text())
targets={"town-timber-frame-house_2054","town-village-house_2063","town-timber-frame-house_2070"}
made=0
for lots in doc.values():
    for uid in sorted(targets & lots.keys()):
        p=lots[uid]
        box=bb[p[1]]
        yaw=p[5]
        forward=(math.sin(yaw),math.cos(yaw))
        right=(math.cos(yaw),-math.sin(yaw))
        reach=box[2]+box[5]+.26
        points=[]
        width=1.12
        for i in range(30):
            d=reach+i*.35
            x,z=p[2]+forward[0]*d,p[4]+forward[1]*d
            surface=[city.surface(x+side*right[0],z+side*right[1]) for side in (-width/2,0,width/2)]
            if not all(surface) or any(m==0 for cross in surface for _,m in cross):
                raise ValueError(uid+" leaves ground or meets a traffic lane before the sidewalk")
            h=max(y for cross in surface for y,_ in cross)+.04
            points.append([x,h,z])
            if all(any(m==1 for _,m in lane) for lane in surface):break
        else:raise ValueError(uid+" has no continuous public sidewalk")
        if len(points)<4:raise ValueError(uid+" approach needs visual review")
        # Start at the exterior threshold and converge gently into the existing sidewalk.
        start_h=p[3]+.06
        deck=points[-1][1]
        for j,(x,y,z) in enumerate(points):
            u=j/(len(points)-1)
            smooth=(1-u)*start_h+u*deck
            points[j]=[round(x,4),round(max(y,smooth),4),round(z,4)]
        if max(abs(a[1]-b[1])/.35 for a,b in zip(points,points[1:]))>.22:
            raise ValueError(uid+" needs steps or a bend instead of a straight approach")
        p[9]["approach"]={"width":width,"points":points,"yaw":yaw}
        print(uid,"%.2f m path"%(len(points)*.35),points[0],points[-1])
        made+=1
assert made==len(targets)
target.write_text(json.dumps(doc,indent=2)+"\n")
