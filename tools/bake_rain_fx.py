"""Generate Tevy Bay's original world puddle mask and rain-normal flipbook."""
import math
from pathlib import Path
import random
import struct
import zlib

ROOT = Path(__file__).resolve().parents[1] / "assets" / "fx"
ROOT.mkdir(exist_ok=True)

def png(path, width, height, rows):
    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data))
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0))
                     + chunk(b"IDAT", zlib.compress(b"".join(b"\0" + row for row in rows), 9))
                     + chunk(b"IEND", b""))

def byte(value):
    return round(255 * max(0, min(1, value)))

N = 256
rng = random.Random(190)
grids = [[[rng.uniform(-1, 1) for _ in range(size)] for _ in range(size)] for size in (16, 48)]

def noise(grid, x, y):
    n = len(grid)
    u, v = x*n/N, y*n/N
    i, j = math.floor(u), math.floor(v)
    a, b = u-i, v-j
    a, b = a*a*(3-2*a), b*b*(3-2*b)
    low = grid[j%n][i%n] * (1-a) + grid[j%n][(i+1)%n]*a
    high = grid[(j+1)%n][i%n]*(1-a)+grid[(j+1)%n][(i+1)%n]*a
    return low*(1-b)+high*b

png(ROOT / "puddle_noise.png", N, N, [
    bytes(v for x in range(N) for v in (byte(.5+.5*noise(grids[0],x,y)), byte(.5+.5*noise(grids[1],x,y)), 0))
    for y in range(N)
])

SIZE = 256
CELL = SIZE // 4
rows = []
for j in range(SIZE):
    row = bytearray()
    for i in range(SIZE):
        frame = i//CELL+4*(j//CELL)
        age = (frame+.5)/16.0
        x, y = ((i%CELL+.5)/CELL-.5)*2.0, ((j%CELL+.5)/CELL-.5)*2.0
        distance = math.hypot(x, y)
        envelope = math.exp(-((distance-.81*age)/.105)**2)
        wave = math.sin((distance-.81*age)*38)*envelope*(1-age)**1.2
        if distance > 0:
            nx, ny = .24*wave*x/distance,.24*wave*y/distance
        else:
            nx=ny=0
        nz=math.sqrt(max(0,1-nx*nx-ny*ny))
        row.extend((byte(.5+.5*nx),byte(.5+.5*ny),byte(.5+.5*nz)))
    rows.append(row)
png(ROOT / "rain_ripples.png", SIZE, SIZE, rows)
