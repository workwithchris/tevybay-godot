"""Native Pinecrest Ridge Green: move parcels around an actual public space."""
import json, math, sys
from pathlib import Path
import check_city_lots as city

city.raw=Path(sys.argv[1])
city.bounds=json.loads(Path(sys.argv[2]).read_text())
source=Path("data/city-redesign-baked.json")
data=json.loads(source.read_text())
plan={
    "north-workshop-building-23":(-29.0,-1162.0,0.10,"res://assets/world/timber-frame-house.glb"),
    "north-red-cottage-24":(-6.6,-1192.1,-2.64,"res://assets/world/village-house.glb"),
    "north-red-cottage-20":(18.4,-1211.0,.57,"res://assets/tool-shed.glb"),
}
patch={}
for f in sorted(city.raw.glob("*.json")):
 for original in json.loads(f.read_text())["props"]:
    model=plan.get(original[0])
    if not model:continue
    x,z,yaw,slug=model
    p=list(original)
    p[2],p[4],p[5]=x,z,yaw
    # Do not keep a stale height when shifting a frontage to a new part of the grade.
    p[3]=max(y for y,_ in city.surface(x,z))
    q=city.plan(p,{"model":slug,"foundation":True})
    patch.setdefault(f.stem,{})[p[0]]=q
assert sum(map(len,patch.values()))==len(plan)
Path("data/pinecrest-green-building-patch.json").write_text(json.dumps(patch,indent=2)+"\n")
for key,row in patch.items():data.setdefault(key,{}).update(row)

def native_floor(x,z,allow_path=False):
    hits=city.surface(x,z)
    if not hits or any(m in ((0,4) if allow_path else (0,1,4)) for _,m in hits):return None
    return max(y for y,_ in hits)

# A practical hillside green: small hard court at the lodge entrance and a
# separate contoured public path climbing from the existing village sidewalk.
boundary=[(-30.5,-1137.1),(-29.5,-1140.5),(-28.9,-1144.0),(-28.5,-1147.0),(-28.5,-1150.5)]
surface={}
def quad(name, verts):
    x,z=sum(v[0] for v in verts)/4,sum(v[2] for v in verts)/4
    tile=f"{math.floor(x/100)}_{math.floor(z/100)}"
    surface.setdefault(tile,{}).setdefault(name,[]).extend([verts[i] for i in [0,1,2,2,1,3]])
skipped=0
for ax,az,bx,bz in [(a[0],a[1],b[0],b[1]) for a,b in zip(boundary,boundary[1:])]:
    dist=math.hypot(bx-ax,bz-az)
    n=math.ceil(dist/.35)
    u,v=-(bz-az)/dist,(bx-ax)/dist
    for i in range(n):
     coords=[(ax+(bx-ax)*t+u*side,az+(bz-az)*t+v*side) for t in (i/n,(i+1)/n) for side in (-.85,.85)]
     y=[native_floor(x,z,True) for x,z in coords]
     if any(h is None for h in y):
        skipped+=1
        continue
     quad("pinecrest-green-path",[[x,round(h+.028,4),z] for (x,z),h in zip(coords,y)])
for ix in range(-36*2,-19*2):
 for iz in range(-1157*2,-1148*2):
    x,z=ix/2,iz/2
    if min(x+36,-19-x)<1 and min(z+1157,-1148-z)<1:continue
    coords=[(x,z),(x+.5,z),(x,z+.5),(x+.5,z+.5)]
    y=[native_floor(a,b) for a,b in coords]
    if any(h is None for h in y) or max(y)-min(y)>.28:continue
    quad("pinecrest-green-court",[[a,round(h+.032,4),b] for (a,b),h in zip(coords,y)])
out=Path("data/island-surface-sectors.json")
surfaces=json.loads(out.read_text())
for existing in surfaces.values():
 for name in list(existing):
    if name.startswith("pinecrest-green-"):existing.pop(name)
for tile,by_shape in surface.items():
 surfaces.setdefault(tile,{}).update(by_shape)
 data.setdefault(tile,{})
out.write_text(json.dumps(surfaces,separators=(",",":"))+"\n")
Path("data/pinecrest-green.json").write_text(json.dumps({
  "start":boundary[0],"walk":boundary,
  "court":[-28.5,-1151.3],
  "props":[
    [slug,x,round(native_floor(x,z)+.033,3),z,yaw,k] for slug,x,z,yaw,k in [
      ("park-bench",-33.3,-1155.7,.10,1.0),
      ("park-bench",-22.2,-1153.7,-1.20,1.0),
      ("a-frame-chalkboard-sign",-27.2,-1150.2,.08,1.0),
      ("scots-pine",-40.7,-1156.0,.72,.60),
      ("scots-pine",-41.8,-1161.3,1.8,.76),
      ("scots-pine",-40.2,-1165.8,2.4,.69),
      ("scots-pine",-19.0,-1161.5,.3,.61),
   ] if native_floor(x,z) is not None
  ],
},indent=2)+"\n")
source.write_text(json.dumps(data,indent=2)+"\n")
print("PINECREST GREEN",sum(len(v)//6 for t in surface.values() for v in t.values()),"paved quads; rejected",skipped,"road/edge path segments")
