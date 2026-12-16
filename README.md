# Tevy Bay — Downhill / Godot
Separate native port of Downhill. The current playable build includes the original six-landmass archipelago, streamed native terrain, and partial gameplay parity. The browser project is only read by the exporter and is not modified.

Open project.godot in Godot 4.7 or newer and press F6 from the scene or F5 to run the main project.
WASD moves/drives, F boards/exits the family sedan at low speed, Space brakes, R resets, V changes camera distance. Click to capture the mouse; Escape releases it.

The cropped 672 × 300 m region comes from Downhill's actual Sunport survey. Ground height/classification, walking edges, road markings, static prop placements, pier position and Food Row bay are read from the existing world generator. Terrain uses a two-meter grid. M opens the local atlas; 1–6 select named locations and Tab shows the full regional survey (not all of it is playable). J starts the local delivery in the Food Row bay and completes it on foot at Working Quay. Delivery progress stays in this Godot project. The original Tevy assets remain the source; the copy here translates browser codecs for Godot and uses smaller texture mips for the pilot. The 3D player and car are original models. Ground, piers, collision, lighting, and the water shader are native Godot work.

This is not the complete game. The original map, basic GPS and traffic, swimming, boats, and ferry travel are playable; overall mission, vehicle, progression, animation, and UI parity is still incomplete. See PORT-ROADMAP.md and ARCHIPELAGO-QA.md. Use the original smoke command for the Sunport slice or run `godot --headless --path . --script res://tests/archipelago_smoke.gd` for the streamed world.

## Re-export the slice
Use Node 22.15+ and the existing dependency install in Downhill. Import into Godot again after changing the world data or its asset copies.

```sh
SRC="$HOME/Desktop/downhill"
PORT="$HOME/Desktop/tevy godot"
"$SRC/node_modules/.bin/esbuild" "$PORT/tools/export-sunport.ts" --alias:source="$SRC/src" --bundle --platform=node --format=esm --outfile=/tmp/tevy-godot-export.mjs
node /tmp/tevy-godot-export.mjs "$SRC" "$PORT"
godot --headless --editor --import --path "$PORT"
godot --headless --path "$PORT" -- --smoke
```

Asset source: the bundled Tevy GLBs and ground materials from the Downhill checkout. Conversion decodes Meshopt, expands quantized mesh attributes for the Godot importer, and copies Basis textures as PNG at a bounded mip size. It does not write to Downhill.

## Original block verification (before the district expansion)
- Godot 4.7.2, Apple M2 MacBook Pro, native Compatibility renderer.
- 43 sourced scene placements plus the original astronaut and family sedan entered the scene.
- The same game scene passed headless and visible checks: grounded spawn, boarding, 40.13 m drive, braking, dry exit, re-entry and collision with a test barrier.
- At 1280 × 720 with a 60 FPS cap, the 180-frame stationary-in-vehicle capture measured 16.69 ms median, 21.52 ms p99, 21.86 ms worst. This is not a city-size or driving FPS benchmark.

## Expanded district verification
- 312 static placements using 51 unique scenery GLBs; with the sedan and astronaut, 314 instances total and 53 unique GLBs.
- Headless and visible M2 smoke tests passed: 37.85 m sedan drive with braking, dry exit, barrier collision, a real walk from Food Row through the marked crossing to Working Quay, delivery and saved completion readback.
- Native stationary 1280 × 720 capture: 16.66 ms median, 17.66 ms p99, 17.76 ms worst (180 frames at a 60 FPS cap). Not a driving or 4K performance claim.
- The separate regional survey lists 6 landmasses, 77 roads, 12 marinas, and 2 bridges. Rebuild it by bundling `tools/export-world-survey.ts` with the same esbuild alias as the Sunport exporter and running it with the port's `data` directory as the only argument.
- Preview images in `preview/`: Sunport-District.jpg, Sunport-Atlas.jpg and Regional-Survey.jpg.

## Native coastal graphics
- Apple Silicon Macs now launch with Mobile rendering on Metal by default. The updated environment, coastline water, ground material filtering, FXAA and wet road/dock materials are shared by all streamed landmasses. No world geometry, imported vehicle models, or collisions were changed for this pass.
- Sunport before/after screenshots are in `preview/Graphics/`. Press N to cycle weather and T to toggle night in the actual game.
- To isolate the previous art direction on the same Mac renderer, run with `-- --classic-graphics`. Use the explicit Godot flag `--rendering-method gl_compatibility` for the complete Compatibility fallback.
- The M2 MacBook Pro 1080p drive from Sunport to Civic and back averaged 60.00 and 60.01 FPS, respectively. p99 was 17.92 and 17.84 ms, and the worst frames were 18.79 and 18.50 ms. 720p averaged 60.00 and 59.90 FPS, worst 19.75 and 35.18 ms. This is a capped visible driving benchmark with ambient traffic disabled for route repeatability, not a locked-60, cold-launch, full-map, or 4K guarantee.
- Repeat: `godot --path . --resolution 1920x1080 --max-fps 60 --script res://tests/archipelago_smoke.gd -- --render-evidence --profile-sunport --sunport-evidence`. Add `--benchmark-rain-night` for the same drive in rain at night.
- At 1080p in rain at night, the same drive averaged 60.00 and 60.01 FPS, with worst frames of 20.00 and 19.16 ms. Headless checks passed both bridges in both directions, six dry arrivals, Working Quay boating and swimming, and both ferry directions.

### Street lighting and building materials
- Original city streetlamps are surveyed into cells. At night, up to five shadow-free spotlights fade between actual lamp heads near the player. A fixture's LED remains visible beyond the real light pool; the pools switch off by day. Streetlights are added only where the world already has the surveyed lamp model.
- Twenty exterior materials across ten original building models use sharper angled texture filtering and tuned material response. The original meshes, masonry and shop textures are retained, and existing illuminated signs/windows use a night-specific intensity. No scene placements or colliders change.
- Matched 1280 × 720 captures: `preview/StreetLighting/`. Toggle the new streets pass independently with `-- --classic-streets`. Run `godot --headless --path . --script res://tests/street_art.gd -- --art-candidate` to check the imported fixtures, exterior materials, light cap, handoff and daytime shutoff.
- Sunport ↔ Civic rainy-night retest at 1080p: 60.00 FPS both ways; p99 17.79/18.07 ms and maximum gaps 19.23/19.15 ms, with route traffic disabled for repeatability.

## City redesign pilot

The native city uses audited cosmetic and structural lot overrides by default. Use `-- --city-original` to compare the original layout without touching the source data. See `CITY-REDESIGN-PLAN.md` and `CITY-REDESIGN-PROGRESS.md`. Captures and the rainy-night drive are in `preview/CityRedesign/`.
