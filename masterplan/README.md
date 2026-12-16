# Estuary blockout

This is the first native stage of TEVY-BAY-MAP-MASTERPLAN.md, following the illustrated region rather than reshuffling the old islands. Open estuary_blockout.tscn in Godot and press F6. Use 1–4 for the regional, Sunport/Palm, northern crossing, and freight views; M switches place labels on/off. The existing project entry point and saves are unchanged.

Built: collidable regional terrain for the mainland horseshoe, crescent Palm and offshore Lighthouse, branching tidal channels, two waterfront banks, an upstream bridge alignment, initial roads, landing reservations and regional landmarks from the existing Tevy models. Ferry and freight lines are water route reservations, not new moving boats. Custom terrain is for planning and collision, not final shore art.

First validation on the Mac mini: 12 landmark support rays; 4 off-shore/inlet separation checks; uninterrupted water under the ferry guide; upstream bridge collision; Metal screenshots. This is a blockout and not yet a verified drive, walk or ferry trip.

## Playable Civic to Palm preview

Open estuary_play.tscn and press F6. Start at Civic Square. Use WASD to walk or drive, F to enter the sedan and to sail once stopped on the deck, and J at Food Row and Working Quay. The preview keeps separate progress and does not replace the main game scene.

The test exercises Food Row to Working Quay on foot, then the same sedan from Civic through Sunport ferry court, onto the ferry, into Palm village, and back the same way. Both landings and the delivery save readback passed on the Mac mini.

Run with Godot using --headless --fixed-fps 60 --path . res://masterplan/estuary_play.tscn -- --play-qa. For in-game screenshots, use --play-capture and --capture-dir pointing to an existing directory instead, without --headless. The test uses physics and accelerated time; this is not an FPS benchmark.

The marked crossing, footpath connections and village approach are still blockout art. Final streetscape, route signage and traffic/GPS integration are separate work. Next is checking the secondary market return and beach links at street level, then opening the road around the whole basin.

## Step 2, first playable slice

Open `estuary_play.tscn` and press F6. You start on the Civic square with the family sedan. WASD to walk or drive, F to get in/out or sail (stop fully on the car deck first), J for the delivery. The scene extends `sunport.gd`, so player, sedan, delivery and ferry are the shipping code; `tevy_ferry.gd` only gained an optional route override. Progress saves to `user://tevy_masterplan_progress.cfg`, separate from the main game.

Added to the layout: Civic square and both ferry courts as level pads, ferry berths, a Civic footpath to the waterfront and a Palm beach path. In play mode the terrain uses a 4 m grid and is the only drive surface; roads are draped on top.

End-to-end check (real input actions, about 2 minutes headless):

```bash
godot --headless --path . res://masterplan/estuary_play.tscn -- --play-qa
```

It covers the Food Row → Working Quay delivery on foot with save/reload, the sedan from Civic down to the ferry, the crossing to Palm, the village lane, the crossing back and the climb to Civic.

Built with the shipping Tevy art (`estuary_town.gd`, `estuary_art.gd`, `estuary_ground.gdshader`):
- The game's sky, sea and tone. Ground is textured from the meadow and lake-sand maps, with sand on Palm, rock on the Lighthouse and no beach behind the Sunport quay.
- Asphalt roads with pavements, kerbs and road paint.
- The Civic square with the town hall, lamps, benches, olive planters, a bus shelter and a kiosk.
- About 380 buildings along the streets and filling the blocks. The town is densest at the square, keeps a view corridor to the ferry, and has paved yards and walled gardens.
- A stone quay along Sunport, three timber piers with moored boats, and a ferry court with queue lanes, bollards, a sign and a harbour office.
- Food Row stalls, the stepped Civic climb with stone walls, and a Palm village with a shop, beach furniture and a turning circle.
- About 2,000 pines and olives.
- Buildings collide on layer 1 only, so floor rays still read the ground.

Rendering is maxed out. The project now uses Forward+ on desktop and Mac (`project.godot`); phones keep the Compatibility renderer. This scene turns on:
- Real-time global illumination (SDFGI, 6 cascades, 128 rays).
- Light volumetric fog.
- SSAO and SSIL at ultra and high.
- Screen-space reflections, plus box-projected reflection probes at the square, Food Row and the ferry court.
- 8192 px shadow atlases with ultra soft filtering.
- TAA with 4x MSAA, and 16x anisotropic filtering.

Full-detail assets, copied from the web build (`~/Desktop/projects/personal/likegta`):
- `node tools/export-hd.mjs <web root> . <slug...>` writes `assets/hd/<slug>.glb` from each model's `lod0`, with textures up to 2048 px. The scene loads these for buildings, props, grass and nearby trees, and uses the light `assets/` models for layout bounds and for trees beyond 220 m.
- `node tools/export-hd-materials.mjs <web root> .` writes the 1k colour, normal and ORM maps for every ground and paving material, and the stone-wall textures, to `assets/hd/`. In this scene, the terrain shader, roads, pavements, plaza and stone use them. The shared `world/*.tres` materials are upgraded at runtime only, so the main game's files are unchanged.

The Palm legs can be rerun alone: `-- --play-qa --leg=palm`. With a display, `-- --play-capture --capture-dir=<dir>` saves establishing views and trip frames.

Still open: interiors and street-level detail (signage, parked cars, people), ferry queue holding behaviour, night lighting beyond a few lamps, and atlas, GPS, traffic and swimming in this scene (step 5).

## Step 3: basin road and villages

- `estuary_town.gd` `build_villages()` dresses Crestview, Basantapur, Pinecrest (garage, shop, fuel), the airfield (hangar, tower, barns, airstrip), Saltwick and Ironhaven (factory, warehouses, cranes, containers). Landmarks are sited on a spiral search for the nearest clear lot; frontage lots stay ~45 m off every turnaround and court.
- Guardrails sit wherever the ground falls more than 6.5 m within 27 m of a basin road, left open at junctions, road ends and bends.
- South Bay walk and parking, Lighthouse walk; QA prints whether every boat landing is on dry ground.
- Deep cuts and fills blend out up to 72 m (`estuary_blockout.gd` `graded()`).

## Tests and quality

- `-- --play-qa` main trip; `-- --play-qa --leg=basin [--from=N]` the 13 basin legs, starting at leg N; `-- --play-capture ...` windowed with screenshots.
- `-- --fps-probe` measures six views. `--quality=ultra|high|medium` (default high, ~55 fps at 1080p on M2 Pro).
