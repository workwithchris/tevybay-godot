"""Authored low-rise mineral wear and runoff for the Civic shopfront pilot."""
import math
from pathlib import Path
import struct
import zlib

w, h = 256, 64
rows = []
for y in range(h):
    out = bytearray()
    on = y/(h-1)
    for x in range(w):
        u = x/(w-1)
        edges = min(1.0, u*11.0, (1.0-u)*11.0)
        ripple = (.54 + .14*math.sin(u*26+math.sin(u*11)) + .10*math.sin(u*81)) 
        fibres = .82 + .10*math.sin(x*1.42+y*.31)+.06*math.sin(x*.54-y*.25)
        floor_band = min(1.0,(1.0-on)*14.0)*min(1.0,max(0.0,on-.21)*2.2)**1.48
        alpha = round(max(0.0,min(1.0,edges*ripple*fibres*floor_band))*189)
        # Warm gray mud with small changes along the plaster line.
        out.extend((60 + round(ripple*10),52 + round(ripple*9),41 + round(ripple*6),alpha))
    rows.append(bytes(out))
def chunk(tag, data):
    return struct.pack(">I",len(data))+tag+data+struct.pack(">I",zlib.crc32(tag+data))
data = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR",struct.pack(">IIBBBBB",w,h,8,6,0,0,0))
data += chunk(b"IDAT",zlib.compress(b"".join(b"\0"+r for r in rows),9))+chunk(b"IEND",b"")
out = Path(__file__).resolve().parents[1] / "assets" / "decals" / "civic-wall-wear.png"
out.write_bytes(data)
