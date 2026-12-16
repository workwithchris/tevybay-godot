"""Survey city edits against the existing terrain, without changing the survey."""
import functools
import json
from pathlib import Path
import math
import sys

raw = Path(".")
bounds = {}

@functools.lru_cache(maxsize=None)
def terrain(tx, tz):
    path = raw / f"{tx}_{tz}.json"
    if not path.exists():
        return []
    meshes = json.loads(path.read_text())["mesh"]
    result = []
    for material, verts, indices in meshes:
        points = list(zip(verts[::3], verts[1::3], verts[2::3]))
        for i in range(0, len(indices), 3):
            a,b,c = (points[j] for j in indices[i:i+3])
            result.append((material,a,b,c,min(a[0],b[0],c[0]),max(a[0],b[0],c[0]),min(a[2],b[2],c[2]),max(a[2],b[2],c[2])))
    return result

def surface_in(x,z,tx,tz):
    u,v=x-tx*100,z-tz*100
    hits=[]
    for m,a,b,c,x0,x1,z0,z1 in terrain(tx,tz):
        if not x0-.002<=u<=x1+.002 or not z0-.002<=v<=z1+.002: continue
        det=(b[2]-c[2])*(a[0]-c[0])+(c[0]-b[0])*(a[2]-c[2])
        if abs(det)<1e-7:continue
        s=((b[2]-c[2])*(u-c[0])+(c[0]-b[0])*(v-c[2]))/det
        t=((c[2]-a[2])*(u-c[0])+(a[0]-c[0])*(v-c[2]))/det
        w=1-s-t
        if min(s,t,w)>=-.001:hits.append((s*a[1]+t*b[1]+w*c[1],m))
    return hits

def surface(x,z):
    tx,tz=math.floor(x/100),math.floor(z/100)
    near_x,near_z=x-tx*100,z-tz*100
    xx=[tx-1,tx] if near_x<12 else ([tx,tx+1] if near_x>88 else [tx])
    zz=[tz-1,tz] if near_z<12 else ([tz,tz+1] if near_z>88 else [tz])
    return [hit for a in xx for b in zz for hit in surface_in(x,z,a,b)]

def rect(row, b, margin=0):
    x,z,dx,dz=b[0]-margin,b[2]-margin,b[3]+2*margin,b[5]+2*margin
    ca,sa=math.cos(row[5]),math.sin(row[5])
    def world(u,v):return row[2]+ca*u+sa*v,row[4]-sa*u+ca*v
    return (x,z,dx,dz,world)

def plan(p, config):
    assert p[6]=="box" and not p[7] and p[8]=="buildings",p
    current=list(p)
    current[1]=config.get("model",p[1])
    b=bounds[current[1]]
    lx,lz,w,d,to_world=rect(current,b)
    samples=[]
    for i in range(math.ceil(w/.58)+1):
        for j in range(math.ceil(d/.58)+1):
            x,z=to_world(lx+w*i/math.ceil(w/.58), lz+d*j/math.ceil(d/.58))
            found=surface(x,z)
            if not found:
                raise RuntimeError(f"{p[0]} footprint missing terrain at {x:.2f}, {z:.2f}")
            if any(m in (0,1) for _,m in found):
                raise RuntimeError(f"{p[0]} intrudes on the road or sidewalk at {x:.2f}, {z:.2f}")
            samples.append(max(y for y,_ in found))
    if config.get("pad_only"):
        depth=round(current[3]-min(samples)+.16,4)
        if not .23<=depth<=3.5:
            raise RuntimeError(f"{p[0]} needs a terrace or has no meaningful exposed footing ({depth:.2f} m)")
        current[9]={"x":lx+w/2,"z":lz+d/2,"width":w*.985,"length":d*.985,"top":.006,"depth":depth,"batch":True}
    elif config.get("foundation"):
        # Put the floor above the whole lot. The exposed retaining face spans
        # from the lowest support to the original model's flat underside.
        lo,hi=min(samples),max(samples)
        current[3]=round(max(p[3],hi-.045),4)
        current[9]={"x":lx+w/2,"z":lz+d/2,"width":w*.995,"length":d*.995,
                    "top":.004,"depth":round(current[3]-lo+.14,4)}
        if current[9]["depth"]>5.6:
            raise RuntimeError(f"{p[0]} needs a new terrace, not a tall foundation: {current[9]}")
    else:
        current[9]=None
    print(p[0],current[1].rsplit('/',1)[-1],len(samples),"samples",
          f"lot {min(samples):.2f}–{max(samples):.2f}m",current[9])
    return current

def main():
    global raw,bounds
    raw, bounds_file, manifest_file, out_file = map(Path, sys.argv[1:])
    bounds=json.loads(bounds_file.read_text())
    manifest=json.loads(manifest_file.read_text())
    sectors={}
    for f in sorted(raw.glob("*.json")):
        d=json.loads(f.read_text())
        for p in d["props"]:
            if p[0] not in manifest:continue
            sectors.setdefault(f.stem,{})[p[0]]=plan(p,manifest[p[0]])
    assert sum(len(s) for s in sectors.values())==len(manifest)
    out_file.write_text(json.dumps(sectors,indent=2)+"\n")

if __name__=="__main__":
    main()
