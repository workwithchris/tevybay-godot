"""Native-only dock-to-market connector and coordinated Sunport lot plan."""
import json, math, sys
from pathlib import Path
import check_city_lots as city

city.raw=Path(sys.argv[1])
city.bounds=json.loads(Path(sys.argv[2]).read_text())
source=Path("data/city-redesign-baked.json")
data=json.loads(source.read_text())
plan={
    "bldg_856":(10,-50,math.pi,"res://assets/world/workshop-building.glb"),
    "town-village-shop_1843":(12.5,-26.5,0,"res://assets/boathouse.glb"),
    "town-village-shop_1834":(-65.0,-23.7,0,"res://assets/world/village-house.glb"),
    "town-village-shop_2226":(-0.2,-79.0,math.pi,"res://assets/tool-shed.glb"),
    "city-infill-sunport-village-front":(-21.2,-33.0,0,"res://assets/newsstand-kiosk.glb"),
    "bldg_710":(-87,-51,math.pi*.5,"res://assets/world/warehouse.glb"),
}
patch={}
for file in sorted(city.raw.glob("*.json")):
 for original in json.loads(file.read_text())["props"]:
    target=plan.get(original[0])
    if not target:continue
    x,z,yaw,slug=target
    row=list(original)
    row[2],row[3],row[4],row[5]=x,0,z,yaw
    # Remove stale foundation metadata from the removed prototype model.
    approved=city.plan(row,{"model":slug})
    if row[0] in {"bldg_856","town-village-shop_1843"}:
        lx,_,lz,w,_,d=city.bounds[slug]
        top=1.455 if row[0]=="bldg_856" else .915
        approved[9]={"x":lx+w/2,"z":lz+d/2,"width":w*.978,"length":d*.978,"top":top,"depth":top+.08,"batch":True}
    patch.setdefault(file.stem,{})[row[0]]=approved
assert sum(map(len,patch.values()))==len(plan)
Path("data/sunport-tideworks-building-patch.json").write_text(json.dumps(patch,indent=2)+"\n")
for key,row in patch.items():data.setdefault(key,{}).update(row)

def floor_at(x,z):
    hits=city.surface(x,z)
    if not hits or any(m in (0,4) for _,m in hits):return None
    return max(y for y,_ in hits)
marks=[(24.25,-9.95),(24.25,-16.0),(24.7,-28),(23.9,-45),(24.6,-62),(35.1,-68),(43,-72),(44,-81),(45,-89.7)]
surfaces={}
for (x,z),(qx,qz) in zip(marks,marks[1:]):
    dist=math.hypot(qx-x,qz-z)
    count=math.ceil(dist/.55)
    sx,sz=-(qz-z)/dist,(qx-x)/dist
    for i in range(count):
        corners=[(x+(qx-x)*t+sx*j,z+(qz-z)*t+sz*j) for t in (i/count,(i+1)/count) for j in (-.88,.88)]
        heights=[floor_at(a,b) for a,b in corners]
        if any(h is None for h in heights):continue
        p=[[a,round(h+.027,4),b] for (a,b),h in zip(corners,heights)]
        tx,tz=map(lambda n: math.floor(n/100),[sum(a for a,_ in corners)/4,sum(b for _,b in corners)/4])
        surfaces.setdefault(f"{tx}_{tz}",[]).extend(p[j] for j in (0,2,1,2,3,1))
existing=Path("data/island-surface-sectors.json")
prior=json.loads(existing.read_text())
for styles in prior.values():styles.pop("sunport-tideworks",None)
for k,verts in surfaces.items():
    prior.setdefault(k,{})["sunport-tideworks"]=verts
    data.setdefault(k,{})
existing.write_text(json.dumps(prior,separators=(",",":"))+"\n")
source.write_text(json.dumps(data,indent=2)+"\n")
Path("data/sunport-tideworks.json").write_text(json.dumps({
 "walk":marks,
 "props":[
  ["park-bench",28.7,-53.0,math.pi/2],
  ["park-bench",29.2,-58.0,math.pi/2],
  ["black-steel-street-bollard",22.9,-31.3,0],
  ["black-steel-street-bollard",25.8,-31.3,0],
  ["black-steel-street-bollard",27.4,-66.9,0],
  ["wooden-pallet-grey",15.6,-40.5,math.pi/2],
  ["pine-supply-crate",13.5,-40.1,0],
 ],
},indent=2)+"\n")
print("SUNPORT TIDEWORKS: %d frontage lots, %d route quads"%(len(plan),sum(len(s)//6 for s in surfaces.values())))
