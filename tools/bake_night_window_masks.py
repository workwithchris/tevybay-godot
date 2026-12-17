#!/usr/bin/env python3
"""Vary existing emissive UV islands without inventing windows on an atlas."""
from collections import deque
from pathlib import Path
import json
import random
import struct
import subprocess
import zlib

HOME = Path(__file__).resolve().parent.parent
OUT = HOME / "assets" / "night-windows"
OUT.mkdir(exist_ok=True)
SOURCES = {
    "office-tower": "office-tower_office_far_emit.png",
    "apartment-block": "apartment-block_apartment_far_emit.png",
}
counts = {}
for family, name in SOURCES.items():
    w = h = 512
    raw = subprocess.check_output(["ffmpeg","-v","error","-i",str(HOME / "assets/model_hd" / name),
                                   "-vf","scale=512:512:flags=lanczos","-f","rawvideo","-pix_fmt","rgb24","-"])
    source = list(zip(raw[0::3], raw[1::3], raw[2::3]))
    # Expanded masks join adjacent mullions; output never brightens black.
    area = bytearray(w*h)
    for i, rgb in enumerate(source):
        if max(rgb) < 14:
            continue
        x, y = i % w, i // w
        for row in range(max(0,y-2),min(h,y+3)):
            for column in range(max(0,x-2),min(w,x+3)):
                area[row*w+column] = 1
    visited = bytearray(w*h)
    groups = []
    for i, i_lit in enumerate(area):
        if visited[i] or not i_lit:
            continue
        visited[i] = 1
        q, component = deque([i]), []
        while q:
            k = q.popleft()
            component.append(k)
            east = (k % w) + 1
            for nxt in (k-w, k+w, k-1 if east > 1 else -1, k+1 if east < w else -1):
                if 0 <= nxt < len(area) and area[nxt] and not visited[nxt]:
                    visited[nxt] = 1
                    q.append(nxt)
        actual = [k for k in component if max(source[k]) >= 14]
        if not 12 <= len(actual) <= 3000:
            continue
        red = sum(source[k][0] > source[k][1]*1.9 and source[k][0] > source[k][2]*1.9 for k in actual)
        wide = max(k%w for k in actual)-min(k%w for k in actual)+1
        tall = max(k//w for k in actual)-min(k//w for k in actual)+1
        if red < len(actual)*.30 and .16 < wide/tall < 7.0:
            groups.append(component)
    counts[family] = len(groups)
    for variant in range(3):
        altered = source.copy()
        rng = random.Random(f"{family}:original-uv:{variant}")
        for group in groups:
            state = rng.random()
            gain = .07 if state < .30 else (.43 if state < .54 else .92)
            for k in group:
                altered[k] = tuple(round(c*gain) for c in source[k])
        def chunk(tag, data):
            return struct.pack(">I",len(data))+tag+data+struct.pack(">I",zlib.crc32(tag+data))
        pixels = b"".join(b"\0"+bytes(c for rgb in altered[y*w:(y+1)*w] for c in rgb) for y in range(h))
        result = b"\x89PNG\r\n\x1a\n"+chunk(b"IHDR",struct.pack(">IIBBBBB",w,h,8,2,0,0,0))+chunk(b"IDAT",zlib.compress(pixels,9))+chunk(b"IEND",b"")
        (OUT / f"{family}-{variant}.png").write_bytes(result)
(OUT / "mask-report.json").write_text(json.dumps(counts,indent=2)+"\n")
print("Generated six bounded window occupancy atlases:",counts)
