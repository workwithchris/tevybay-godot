"""Generate the native HUD chart from the same coordinates as the atlas."""
import json
from pathlib import Path
from PIL import Image, ImageDraw
ROOT=Path(__file__).resolve().parent.parent
def read(name):return json.loads((ROOT/"data"/(name+".json")).read_text())
SIZE=3072
EXTENT=3600.0
K=SIZE/EXTENT
def world(x,z):return (x+EXTENT/2)*K,(z+EXTENT/2)*K
im=Image.new("RGB",(SIZE,SIZE),"#202a2e")
d=ImageDraw.Draw(im)
geo=read("archipelago")
for _,pts in geo["shores"]:
    d.polygon([world(x,z) for x,z in pts],fill="#474f4a")
survey=read("world-survey")
ox,oz=geo["origin"]
for r in sorted(survey["roads"],key=lambda row:row["arterial"]):
    pts=[world(x-ox,z-oz) for x,z in r["points"]]
    if len(pts)<2:continue
    wide=max(3,round(r["width"]*.57*K))
    d.line(pts,fill="#303b39",width=wide+3,joint="curve")
    d.line(pts,fill="#b6b8a7" if r["arterial"] else "#a2a795",width=wide,joint="curve")
for bridge in survey["bridges"]:
    d.line([world(x-ox,z-oz) for x,z in bridge],fill="#b6b8a7",width=7,joint="curve")
for dock in geo["docks"]:
    d.line([world(*dock[k]) for k in ["start","deck","end"]],fill="#7d9691",width=3,joint="curve")
for verts in read("heritage-walk-sectors").values():
    for i in range(0,len(verts)-2,3):d.polygon([world(x,z) for x,_,z in verts[i:i+3]],fill="#a8a795")
for group in read("heritage-sectors").values():
    for a in group:
        x,_,z=a["p"]
        for hit in a.get("collision",[]):
            if "poly" in hit:d.polygon([world(x+u,z+v) for u,v in hit["poly"]],fill="#687470")
im.save(ROOT/"ui"/"bay_chart.png",optimize=True)
