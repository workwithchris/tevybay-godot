"""Bake tiny seamless color and normal pairs for the native material preview."""
import math
import random
import struct
import zlib
from pathlib import Path

SIZE = 128
OUT = Path(__file__).resolve().parents[1] / "assets/material-detail"


def png(path, channels, texel):
    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
    rows = bytearray()
    for y in range(SIZE):
        rows.append(0)
        for x in range(SIZE):
            rows.extend(texel(x, y))
    mode = 6 if channels == 4 else 2
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", SIZE, SIZE, 8, mode, 0, 0, 0))
                     + chunk(b"IDAT", zlib.compress(rows, 9)) + chunk(b"IEND", b""))


def material(name, seed, frequencies, strengths, normal_strength, darkness):
    rng = random.Random(seed)
    grid = [[rng.random() for i in range(n*n)] for n in frequencies]
    def grid_at(x, y, n, cells):
        u, v = x*n/SIZE, y*n/SIZE
        ix, iy = math.floor(u), math.floor(v)
        fx, fy = u-ix, v-iy
        fx, fy = fx*fx*(3-2*fx), fy*fy*(3-2*fy)
        a = cells[(iy%n)*n+(ix%n)]
        b = cells[(iy%n)*n+((ix+1)%n)]
        c = cells[((iy+1)%n)*n+(ix%n)]
        d = cells[((iy+1)%n)*n+((ix+1)%n)]
        return (a+(b-a)*fx)*(1-fy) + (c+(d-c)*fx)*fy
    height = [sum(w*grid_at(x,y,n,g) for n,w,g in zip(frequencies,strengths,grid))
              for y in range(SIZE) for x in range(SIZE)]
    def z(x,y):
        return height[(y%SIZE)*SIZE+(x%SIZE)]
    def byte(value):
        return round(max(0.0,min(255.0,value)))
    def albedo(x,y):
        tint = byte(255-darkness*(1-z(x,y)))
        return (tint,tint,tint,255)
    def normal(x,y):
        nx=(z(x-1,y)-z(x+1,y))*normal_strength
        ny=(z(x,y-1)-z(x,y+1))*normal_strength
        d=math.sqrt(1+nx*nx+ny*ny)
        return tuple(byte((c/d*.5+.5)*255) for c in (nx,ny,1))
    png(OUT / f"{name}-detail.png",4,albedo)
    png(OUT / f"{name}-normal.png",3,normal)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    material("masonry",45,(6,17,39,83),(.12,.26,.38,.24),1.1,22)
    material("paint",71,(28,57,93),(.10,.24,.66),.14,2)
