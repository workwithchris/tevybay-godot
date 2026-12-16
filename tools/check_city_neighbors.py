"""Compare new plan-view overlaps against the original lot layout."""
import glob
import json
import math
from pathlib import Path
import sys

raw, edits, dimensions = sys.argv[1:]
props = [p for f in glob.glob(raw+"/*.json") for p in json.loads(Path(f).read_text())["props"]]
replacements = {k: v for rows in json.loads(Path(edits).read_text()).values() for k,v in rows.items()}
old = {p[0]: p for p in props}
neighborhood={p[0] for p in props if p[6]=="box" and any(math.hypot(p[2]-q[2],p[4]-q[4])<58 for q in replacements.values())}
if dimensions == "--list":
    print("\n".join(sorted({old[k][1] for k in neighborhood}|{p[1] for p in replacements.values()})))
    raise SystemExit
bounds=json.loads(Path(dimensions).read_text())

def corners(p):
    x,_,z,w,_,d=bounds[p[1]]
    cs,sn=math.cos(p[5]),math.sin(p[5])
    return [(p[2]+cs*u+sn*v,p[4]-sn*u+cs*v)
            for u,v in [(x,z),(x+w,z),(x+w,z+d),(x,z+d)]]

def intersect(a,b):
    for p in (a,b):
        for i,j in [(0,1),(0,3)]:
            dx,dz=p[j][0]-p[i][0],p[j][1]-p[i][1]
            norm=math.hypot(dx,dz)
            if norm<=1e-8:continue
            proj=lambda pts: [(-dz*u+dx*v)/norm for u,v in pts]
            aa,bb=proj(a),proj(b)
            if min(max(aa),max(bb))-max(min(aa),min(bb))<=.14:return False
    return True

reported=set()
for a, replacement in replacements.items():
    candidate=corners(replacement)
    orig=corners(old[a])
    for b in sorted(neighborhood-{a}):
        before,after=old[b],replacements.get(b,old[b])
        if math.hypot(before[2]-replacement[2],before[4]-replacement[4])>58:continue
        if intersect(candidate,corners(after)) and not intersect(orig,corners(before)):
            reported.add(tuple(sorted((a,b))))
print("NEW BOX FOOTPRINT OVERLAPS",len(reported))
for a,b in sorted(reported): print(a,b,old[b][1],old[b][2:5])
raise SystemExit(1 if reported else 0)
