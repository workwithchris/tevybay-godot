# Fixed graphics comparison captures

The graphics harness snapshots eight surveyed views in four weather/time states at exactly 1920×1080. Reference folder: `baseline/`. Keep a separate folder per feature so the baseline is never overwritten. The images are output files, not resources to import into the game.

```sh
/Applications/Godot.app/Contents/MacOS/Godot --path . \
  --script res://tests/native_graphics_live.gd -- \
  --qa-first-job --qa-north --qa-graphics --golden \
  --capture-dir=/tmp/tevy-golden-variant
```

Optional filters: `--golden-presets=ultra`, `--golden-pose=civic-boulevard`, `--golden-state=rain-night`. The default keeps 90 settling frames per shot. Use a separate output folder on every run. Existing screenshots and settings are not touched when the recommended QA flags are present.

`timings.jsonl` contains render CPU timing, intervals between presented frames, viewport GPU timings when available, draw counts and reported texture memory. On this M2/Metal configuration the engine's per-viewport GPU counter may report zero; this is logged as unavailable (null), not as zero-cost rendering. Do not use an invalid or wrapped texture-memory counter in a budget decision. Measurements are fixed scenic shots, not a replacement for traffic-on 1080p traversal tests.
