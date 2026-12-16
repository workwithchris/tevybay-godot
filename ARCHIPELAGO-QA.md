# Native archipelago port

The Godot scene now loads the world in 100 m sectors. Original road/land triangles and near-shore banks are exported from the Downhill terrain generator, including local grade and shoreline curves. Native collision sectors and road paint are derived from that export, and two separate deck meshes connect Palm and Lighthouse. Reference assets are copied; the browser repository and deployment are not modified.

- 487 sectors cover six landmasses, with 2,674 static placements across 147 GLBs. Ten unavailable original model slugs are recorded in `data/archipelago.json`, not silently replaced.
- The native editor uses the Compatibility renderer. Sunport and Civic have the best current gameplay coverage; this is not a map-wide quest, road-collision, or 60 FPS certification.
- Native pedestrian and traffic pilots reuse surveyed waypoint routes. The ferry carries pedestrians through the original crossing. It does not support drive-on/drive-off vehicles in this build.
- `M` atlas, `Tab` regional chart, arrows select, `G` route, `Enter` travel on foot. `F` enter/exit car or boat, or board the ferry from its surveyed terminal. `N` preview climate, `T` day/night, `P` native FPS overlay, `R` reset.
- Working Quay delivery progression stays in a separate native save. No existing browser saves are imported or overwritten.
- Exact vehicle suspension/tuning, most original missions, protected interiors, physics props, aircraft, drive-on ferry, snow accumulation and full weather/surface parity remain outstanding.

## Run the verified world tests

```sh
godot --headless --editor --import --path .
godot --headless --fixed-fps 60 --path . --script res://tests/archipelago_smoke.gd
godot --headless --path . -- --smoke
```

The integrated headless route exercised Sunport→Civic and back (about 181 m each way), both bridges both ways, dry foot arrivals on all six landmasses, 43.2 m of speedboat travel followed by ocean disembarkation, and both legs of the 505 m pedestrian ferry. It confirmed live traffic, a 183.3 m road route, rain particles and night headlights. A separate smoke exercised low-speed vehicle entry/exit and the saved Food Row delivery. For regression comparisons the full test disables ambient traffic after checking that the active pool spawns.

## Rebuild the world

Build `tools/export-archipelago.ts` and `tools/export-road-nav.ts` with the same esbuild source alias as the Sunport project setup. For the archipelago exporter, pass the original checkout, the port root and an empty temporary raw-sector directory. Run `node tools/export-surface-detail.mjs "$SRC" "$PORT"` to prepare native PBR copies. Run headless editor import before `godot --headless --script res://tools/bake_archipelago.gd -- /absolute/raw-sector-folder`. The road exporter takes the output path `data/road-nav.json`. Use `--pilot` to switch back to the retained flat Sunport reference scene data.

## Visual comparison gate

Current technology pass: genuine Tevy normal/roughness textures on asphalt, pavements and plaza, budgeted existing Tevy assets, warm pools around Food Row, cool dock light, rain, fog, snow particles, and the route atlas. Before calling visuals or experience better than the web build, compare matching day, rain and night views and the same driven route. Pay attention to visual sharpness, lane/curb readability, scenery anchoring, worst-frame pauses, and input feel. Do not swap a better screenshot for a slower game.

The final native art pass added road/plaza normal and roughness maps, night harbour light pools, original sample-based audio, stamina and motion transitions. The original visual export shader remains unchanged. Diagnosed an apparent floating astronaut and pedestrian problem: Godot reports a generic skinned AABB extending to y=-1, but the actual rig toes are at ~0.022 m above the actor floor. The native placement now uses the skin origin rather than adding one meter. `tests/character_alignment.gd` verifies toe clearance with the actual rig.

Before the final foot/audio fixes, a visible 720p M2 run after paced sector loading and surface detail changes recorded Sunport→Civic at 56.5 FPS average, 17.86 ms p99 and 450 ms worst; the reverse was 60.0 FPS, 17.29 ms p99 and 18.28 ms worst. Sector instantiation/attachment itself peaked at 0.7 ms in those two legs, so do not assume it caused the stall; profile deferred renderer work separately. A diagnostic six-leg run before pacing saw a 722 ms peak. These are different runs and not evidence that all stalls were reduced.
