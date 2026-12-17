"""Verify the native graphics baseline metadata and image dimensions."""
import json
import math
import struct
import sys
from pathlib import Path

poses = "sunport-quay civic-boulevard food-row saltwick pinecrest harbour-grazing ironhaven palm-bridge".split()
states = "clear-day dusk rain-night fog".split()
profiles = "performance high ultra".split()
expected = {f"{pose}-{state}-{profile}" for pose in poses for state in states for profile in profiles}
root = Path(sys.argv[1]) if len(sys.argv) > 1 else Path("preview/Golden/baseline")
manifest = root / "timings.jsonl"
rows = [json.loads(line) for line in manifest.read_text().splitlines()]
by_name = {row["shot"]: row for row in rows}
if set(by_name) != expected or len(rows) != len(expected):
    raise SystemExit(f"Expected {len(expected)} distinct records, got {len(rows)}; missing {sorted(expected - set(by_name))}")
for name, row in by_name.items():
    with (root / f"{name}.png").open("rb") as pic:
        signature, ihdr, width, height = struct.unpack(">8s8sII", pic.read(24))
    assert signature == b"\x89PNG\r\n\x1a\n" and ihdr == b"\x00\x00\x00\x0dIHDR", name
    assert (width, height) == (1920, 1080) and row["resolution"] == [width, height], name
    assert row["draw_calls"] > 0 and row["present_median_ms"] > 0, name
    assert math.isfinite(row["render_cpu_median_ms"]), name
print(f"Verified {len(rows)} exact 1080p PNGs and timings.")
print(f"GPU timing available in {sum(r['gpu_median_ms'] is not None for r in rows)} of {len(rows)} records.")
