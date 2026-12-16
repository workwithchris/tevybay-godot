"""Generate a standalone patch for actual Crestview door-to-sidewalk links."""
import json
import math
from pathlib import Path
import sys
import check_city_lots as city

raw, bounds, baked, output = map(Path, sys.argv[1:])
city.raw = raw
city.bounds = json.loads(bounds.read_text())
already_baked = {k: p for sector in json.loads(baked.read_text()).values() for k, p in sector.items()}
# Use only bundled Tevy models, and keep all three existing parcel centers.
plan = {
    "town-korean-villa-block_1987": (None, -.38),
    "bldg_1223": ("res://assets/noodle-shop.glb", 0.0),
    "district-crestview-1-0": (None, -.38),
}
patch = {}
for f in sorted(raw.glob("*.json")):
    for prop in json.loads(f.read_text())["props"]:
        key = prop[0]
        if key not in plan:
            continue
        source = list(already_baked.get(key, prop))
        model, angle = plan[key]
        source[5] = prop[5] + angle
        lot = city.plan(source, {"model": model or source[1], "foundation": True})
        box = city.bounds[lot[1]]
        yaw = lot[5]
        forward = (math.sin(yaw), math.cos(yaw))
        side = (math.cos(yaw), -math.sin(yaw))
        width = 1.14
        points = []
        step = .35
        for i in range(45):
            d = box[2] + box[5] + .30 + i * step
            x, z = lot[2] + forward[0] * d, lot[4] + forward[1] * d
            lanes = [city.surface(x + u * side[0], z + u * side[1]) for u in (-width / 2, 0, width / 2)]
            assert all(lanes) and not any(m == 0 for lane in lanes for _, m in lane), (key, "road footprint")
            points.append([x, max(y for lane in lanes for y, _ in lane) + .031, z])
            if all(any(m == 1 for _, m in lane) for lane in lanes):
                break
        else:
            raise RuntimeError(key + " has no reachable sidewalk")
        start = lot[3] + .046
        finish = points[-1][1]
        for i, (x, ground, z) in enumerate(points):
            t = i / (len(points) - 1)
            points[i] = [round(x, 4), round(max(ground, start * (1 - t) + finish * t), 4), round(z, 4)]
        grade = max(abs(a[1] - b[1]) / step for a, b in zip(points, points[1:]))
        assert grade <= .24, (key, grade)
        lot[9]["approach"] = {"points": points, "width": width, "yaw": yaw}
        patch.setdefault(f.stem, {})[key] = lot
        print(f"{key}: {(len(points)-1)*step:.2f} m connection, max grade {grade:.1%}, {points[0]} → {points[-1]}")
assert sum(map(len, patch.values())) == len(plan)
output.write_text(json.dumps(patch, indent=2) + "\n")
