"""Tevy Bay procedural street-wear textures and road graph placement."""
import json
import math
from pathlib import Path
import random
import struct
import zlib

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets/decals"
OUT.mkdir(exist_ok=True)
SIZE = 128
def png(path, side, rows):
    def part(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data))
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + part(b"IHDR", struct.pack(">IIBBBBB", side, side, 8, 6, 0, 0, 0))
                     + part(b"IDAT", zlib.compress(b"".join(b"\0" + row for row in rows), 8)) + part(b"IEND", b""))

def smooth(low, high, value):
    x = max(0, min(1, (value-low)/(high-low)))
    return x*x*(3-2*x)

def color(tile, x, y, randomize):
    end = 1-smooth(.60,.97,abs(y))
    noise = randomize-.5
    if tile <= 2:
        d = math.hypot(x*.87,y*.78)+noise*.15+.09*math.sin(x*24+y*19)
        return (24, 21, 19), (.36+tile*.08)*(1-smooth(.12,.72,d))*end
    if tile <= 5:
        k=tile-2
        dx=abs(x-.19*math.sin(y*8+k)-.08*math.sin(y*30-k))
        return (25,27,29), .80*(1-smooth(.018,.058,dx))*end
    if tile <= 7:
        d=max(abs(x)*.99,abs(y)*.99)+noise*.05+.045*math.sin(x*27+y*18)
        shade=round((54 if tile==6 else 73)+noise*13)
        return (shade,shade,shade+3), .66*(1-smooth(.57,.81,d))
    if tile==8:
        d=math.hypot(x,y)
        iron=76 if d>.69 else (52 if int((x+1)*23)%3==0 and int((y+1)*24)%4==0 else 61)
        return (iron+5,iron+4,iron), 1-smooth(.76,.82,d)
    if tile==9:
        d=max(abs(x)*1.16,abs(y)*.87)
        iron=42 if int((x+1)*12)%3==0 else 93
        return (iron+2,iron+1,iron), 1-smooth(.78,.92,d)
    if tile<=11:
        dx=abs(abs(x-.13*math.sin(y*3+tile))-.45)
        return (22,23,23), .54*(1-smooth(.068,.16,dx))*end*(.72+noise*.5)
    if tile==12:
        d=math.hypot(x,y)
        return (112,105,90), .66*(1-smooth(.08,.39,d))*max(0,noise+.7)
    if tile<=14:
        dx=abs(x-.15*math.sin(y*10+tile))
        return (37,31,25), .61*(1-smooth(.08,.72,dx))*end*(.55+noise*.50)
    return (126,122,109), .32*(1-smooth(.10,.78,math.hypot(x,y)))*max(0,noise+.8)

tiles=[]
orm_tiles=[]
normal_tiles=[]
for tile in range(16):
    rng=random.Random(771+tile)
    rows=[]
    for j in range(SIZE):
        row=bytearray()
        for i in range(SIZE):
            rgb, alpha=color(tile,(i+.5)/SIZE*2-1,(j+.5)/SIZE*2-1,rng.random())
            row.extend((*rgb,round(255*max(0,min(1,alpha)))))
        rows.append(row)
    tiles.append(rows)
    png(OUT/f"wear_{tile:02}.png",SIZE,rows)
    rough=108 if tile in (0,1,2,8,9,13) else 222
    metal=122 if tile in (8,9) else 0
    orm=[bytes(v for x in range(SIZE) for v in (245,rough,metal,255)) for y in range(SIZE)]
    normal=[]
    for j in range(SIZE):
        line=bytearray()
        for i in range(SIZE):
            nx=(rows[j][min(i+1,SIZE-1)*4+3]-rows[j][max(i-1,0)*4+3])*.18
            ny=(rows[min(j+1,SIZE-1)][i*4+3]-rows[max(j-1,0)][i*4+3])*.18
            line.extend((round(max(0,min(255,128+nx))),round(max(0,min(255,128+ny))),255,255))
        normal.append(bytes(line))
    orm_tiles.append(orm)
    normal_tiles.append(normal)
    if tile in (0,1,2,6,7,8,9):
        png(OUT/f"wear_{tile:02}_orm.png",SIZE,orm)
    if tile in (8,9):
        png(OUT/f"wear_{tile:02}_normal.png",SIZE,normal)
for name,matrix in (("albedo",tiles),("orm",orm_tiles),("normal",normal_tiles)):
    png(OUT/f"street_atlas_{name}.png",SIZE*4,[b"".join(matrix[(j//SIZE)*4+i][j%SIZE] for i in range(4)) for j in range(SIZE*4)])

graph=json.loads((ROOT/"data/road-nav.json").read_text())
nodes=graph["nodes"]
rng=random.Random(35011)
sectors={}
zones=[(-376, -65, 292, 520), (92, 359, 344, 561)]
def place(cell,x,z,yaw,w,h):
    key=f"{math.floor(x/100)}_{math.floor(z/100)}"
    sectors.setdefault(key,[]).append([cell,round(x,3),round(z,3),round(yaw,4),w,h])
for i,(ink,out) in enumerate(graph["edges"]):
    ox,oz=nodes[ink]
    tx,tz=nodes[out]
    dx,dz=tx-ox,tz-oz
    d=math.hypot(dx,dz)
    if not 5<=d<=30:continue
    x,z=(ox+tx)*.5,(oz+tz)*.5
    rot=math.atan2(dx,dz)
    marked=any(x0<=x<=x1 and z0<=z<=z1 for x0,x1,z0,z1 in zones)
    if rng.random() < (.36 if marked else .20):
        place(rng.choice([3,4,5,6,7,10,11]),x+dz/d*2.65,z-dx/d*2.65,rot,rng.uniform(.65,2.25),rng.uniform(2.0,4.45))
    if i%8==3:place(8,x-dz/d*2.50,z+dx/d*2.50,rot,.77,.77)
    if i%6==0:place(9,x+dz/d*6.35,z-dx/d*6.35,rot,.52,.84)
    if marked and i%3==0:place(14,x-dz/d*6.1,z+dx/d*6.1,rot,.82,3.20)
# Seed the audited boulevard and free-roam parking areas with relevant small details.
for site in [(74.50,-33.33),(-54.50,-20.83),(137.84,-271.25),(-69.02,-790.95),(-18,-11)]:
    place(1,*site,0,1.60,2.40)
place(8,64.2,-102.6,0,.82,.82)
place(9,67.48,-107.3,0,.62,.81)
place(6,61.9,-113.0,.06,2.27,3.21)
for i,z in enumerate(range(-179,-72,7)):
    place([4,9,6,10,8,14][i%6],58.1 if i%2==0 else 66.3,z,0,1.12,3.20)
(ROOT/"data/graphics-street-wear.json").write_text(json.dumps(sectors,separators=(",",":"))+"\n")
print(sum(map(len,sectors.values())), "street wear positions across",len(sectors),"sectors")
