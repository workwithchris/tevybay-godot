# Tevy Bay — Downhill / Godot
Separate native port of Downhill. The current playable build includes the original six-landmass archipelago, streamed native terrain, and partial gameplay parity. The browser project is only read by the exporter and is not modified.

**Interface:** Esc opens Pause (Game / Map / Settings), M opens the atlas, and G opens Settings. The atlas still uses Tab to switch views and G to set a route. In Settings, Left/Right changes a focused option; Graphics quality and 3D resolution are separate and persist alongside volume. The gameplay HUD keeps the bottom-right clear. The round north-up minimap uses the actual map, shows the route or waypoint when set, and zooms out in vehicles. Rebuild its map with `python3 tools/bake_hud_chart.py` (Pillow required).
Open project.godot in Godot 4.7 or newer and press F6 from the scene or F5 to run the main project. F5 opens the title menu; choose **Play** to enter the world. F6 from sunport.tscn or `-- --skip-title` starts directly in the world.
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

## Native graphics presets

Press **G → Graphics preset** in the main game on Forward+. Ultra is the default for players without a saved graphics preset. Resolution remains separate: select **Native · 100%** for the sharpest image, or lower it without replacing the texture maps. Performance retains the coastal art with simpler shadows and without screen-space reflections or indirect light. High adds contact shading and improves shadows. Ultra also uses mipmapped 1K color/normal/roughness maps for asphalt, paving, cobbles, meadow and sand, 16× anisotropic filtering, temporal AA, 4096 px directional shadows, sky reflections and screen-space indirect light. Screen-space reflections are off in the main scene after testing their cost on Metal. Ultra also streams higher-resolution, UV-compatible source maps for 43 model families, up to 2K. It does not substitute textures made for different mesh UVs; models with no matching higher-resolution source stay unchanged. Mobile and Compatibility do not expose this Forward+ preset selector.

The coast uses scene depth for clear shallows, broken wash along the bank and darker open water. High and Ultra add fine near-camera ripples; Performance keeps the broader swell. This visual pass does not move the water surface or change swimming. To compare it in the main scene, run the Forward+ capture test with `godot --path . --script tests/native_water_live.gd -- --qa-graphics`.

Mac / Forward+ verification at native 720p, isolated preferences:

```sh
godot --path . --resolution 1280x720 --script tests/native_graphics_live.gd -- --qa-graphics
```

This is a matched stationary waterfront comparison, not a driving or 4K benchmark.

## Native coastal graphics
- On this checkout the main scene uses Forward+ on Metal on Apple Silicon by default. The updated environment, coastline water, ground material filtering, FXAA and wet road/dock materials are shared by all streamed landmasses. No world geometry, imported vehicle models, or collisions were changed for this pass.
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

## Road turns and tyre contact

- Ambient traffic routes round every survey corner into a circular arc (9 m by default, capped at 45% of each leg) and cut any bend still over 8°. Traffic slows for each curve in time, at about 3.4 m/s² of sideways acceleration, and steers from the chord between its axles.
- Every land vehicle (traffic, drivable, parked) is seated using its own `wheel_FL/FR/RL/RR` nodes. Four short rays find the road under the tyres, a plane is fitted through them, and per-wheel travel (±20 cm for traffic, ±30 cm for drivable cars) absorbs kerbs and twisted crossfall. For drivable cars this is visual only: the physics collider is unchanged. Traffic wheels now spin and steer. Traffic within 75 m of the camera gets the ray fit; stopped cars reuse their last fit. Shared code: `vehicle_ground.gd`.
- The GPS line on the atlas and minimap rounds junction corners into 8 m arcs (`RoadNav.display_path()`). The navigation path itself is unchanged.
- `godot --headless --path . --script res://tools/audit_traffic_roads.gd -- --write` checks every route's four tyre tracks against the asphalt triangles in the shipped sectors, with the runtime bridges counted as road. Where a lane strays off the asphalt edge it shifts the lane sideways by up to 2 m and writes `data/traffic-route-tuning.json`. The only known exception is the market van's loop onto the cobbled Food Row quay, which is on cobbles by design. Other modes:
  - `--kinks`: road steps on routes; exits 1 if any are found.
  - `--twist`: crossfall twist under a car's wheelbase.
  - `--steep`: the steepest route points (the source of the hill fixtures).
  - `--seams`: height disagreements where two sectors overlap at an edge.
- `godot --headless --path . --script res://tools/repair_road_relief.gd [-- --dry-run]` smooths listed spots in the baked terrain: mesh, collider and props move by one height field and save compressed. It has two repairs so far: a 41° step at (382,-569) in sector 3_-6, and the North Coast hillside junction at (305,-1199), where 3_-13 bridges a hole in 3_-12 with one steep triangle. Each repair is applied only once (tracked by scene meta).
- Check: `godot --headless --path . --script res://tests/vehicle_wheel_contact_live.gd` (add `-- --report` to list each miss). It fails on any heading snap over 20°, or on any tyre floating more than 3 cm above the road or sunk more than 5 cm into it. It covers all 7 vehicle classes as traffic and when driven, the 8 steepest route stretches (traffic plus a driven pickup), and a sedan running along and then mounting a 10.5 cm kerb.
- Cost: `godot --headless --path . --script res://tests/vehicle_ground_cost.gd` times the per-tick CPU with tyre contact on and off. Pass `--wheel-contact-off` to the game or to a pace test for an A/B comparison.
- Rendered captures of traffic mid-turn and a sedan driving a bend: `godot --path . --script res://tests/road_turns_capture.gd -- --out <dir>`.

## City redesign pilot

The native city uses audited cosmetic and structural lot overrides by default. Use `-- --city-original` to compare the original layout without touching the source data. See `CITY-REDESIGN-PLAN.md` and `CITY-REDESIGN-PROGRESS.md`. Captures and the rainy-night drive are in `preview/CityRedesign/`.

The main Forward+ scene uses shared terrain finishes across streamed sectors: varied meadow texture, damp waterfront sand, rain darkening, and patchy snow with lighter accumulation on paved roads. District tints, surveyed geometry and collision are unchanged. Surveyed stone foundations use the existing stone maps at a tighter, world-aligned scale. Pass `--terrain-original` after `--` to compare the original regional terrain and foundation appearance without turning off the HD asset preset.
