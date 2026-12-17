# Tevy Bay fleet rollout

## Four-car road pilot

| Model | Free-roam location | Native lot X / Z |
| --- | --- | --- |
| Family Estate Car | Civic Boulevard south, east of the boulevard by Sunport | 74.50 / -33.33 |
| Kei Van | Sunport, west of Food Row | -54.50 / -20.83 |
| Off-Road 4x4 | Pinecrest lower approach, southeast of the garage | -69.02 / -790.95 |
| Classic 1970s Coupe | Downtown, northeast of its Atlas arrival | 137.84 / -271.25 |

These are free-roam rides, not jobs or replacements for the original Family Sedan. Press F beside a car to enter it, and F again once stopped to get out. The standard save IDs and ambient traffic mix stay unchanged. New rides stream in near their own lots; unvisited distant cars are not mounted at startup. The two nearby rides can now load and render under the startup veil; this moves their first draw out of active driving. An untouched car is retired beyond 155 m, but a car the player used stays in the current session.

All four Tevy CC0 source downloads were checked against the versioned catalog's SHA-256 and converted with the existing Godot GLB pipeline. Their combined converted size is 3,984,036 bytes; that's source asset size, not video memory. The game uses one source LOD per car (LOD1) with Godot-generated mesh LOD enabled by the model importer. See `data/fleet-pilot-assets.json` for provenance and `tools/import-fleet-pilot.mjs` for reproducible inputs.

The isolated, headless Godot smoke uses the real game scene and its normal input actions. It verified all four cars spawned in their lots, had four identifiable grounded wheels, boarded with F, drove and steered 6.64–9.97 m, braked without collision damage, and exited onto dry ground with F. A second headless run (traffic disabled to isolate the road geometry) drove each car from its real lot onto the adjacent road, then verified a damage-free stop and dry exit. The estate uses the flush opening to the northbound extent of its parking approach rather than crossing the raised curb directly. Travel was 21.92 m (estate), 15.72 m (Kei van), 18.87 m (4×4), and 16.89 m (coupe). These results are not a traffic soak or GPU benchmark.

Run from the project root:
```sh
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . \
  --script res://tests/fleet_road_exits_live.gd -- --qa-first-job --qa-north --qa-graphics
```

## Native 1080p traffic-on performance

Apple M2, Metal Forward+, exact 1920 × 1080 viewport, rain at night, traffic enabled, 60 FPS cap. Same 180 m Sunport–Civic run and return at each preset. First traversal does not mean a purged OS disk or shader cache. The test corridor mounted the estate and Kei van after the startup change; it does not benchmark Pinecrest or Downtown. One pair per condition, so treat deltas as spot measurements, not statistically isolated GPU costs.

| Preset / fleet condition | First drive avg / p99 / max | Return avg / p99 / max |
| --- | --- | --- |
| High off | 60.02 fps / 18.17 / 29.16 ms | 60.00 fps / 19.12 / 28.08 ms |
| High enabled, no fleet prewarm | 53.57 fps / 20.39 / 1130.84 ms | 60.00 fps / 19.15 / 33.52 ms |
| High enabled, nearby fleet prewarmed | 60.00 fps / 18.11 / 32.26 ms | 60.00 fps / 19.41 / 31.29 ms |
| Ultra off | 57.69 fps / 24.05 / 39.20 ms | 58.14 fps / 20.04 / 34.32 ms |
| Ultra enabled, no fleet prewarm | 54.46 fps / 32.68 / 349.73 ms | 58.93 fps / 20.09 / 34.93 ms |
| Ultra enabled, nearby fleet prewarmed | 57.76 fps / 26.82 / 40.11 ms | 58.94 fps / 21.46 / 31.23 ms |

The large stalls did not recur after local startup warming. High passed on the warmed test. Ultra still misses the 22 ms first-pass p99 goal, even with fleet disabled, so the next production batch stays gated. The startup warm phase lasted 850 ms on High and 1,644 ms on Ultra in the warmed runs; this is not the total game launch time.

Run `tests/civic_pilot_performance.gd` using the normal Godot binary (not headless), passing `-- --qa-first-job --qa-north --qa-graphics --pilot-exact --fleet-pace`. Add `--pilot-high` for High, `--fleet-disabled` for the fleet-off control, or `--fleet-cold` to skip the fleet prewarm on purpose. Do not run alongside a normal play window. Logs include fleet mount counts and >50 ms hitch locations.

## Still open

- Repeat the matched traffic-on benchmark and fix the remaining Ultra first-pass pacing miss; measure Downtown’s coupe and Pinecrest’s 4×4 separately.
- Validate model appearance and road departures in the live traffic-on run. Then try the other everyday cars in budgeted lots.
- Remaining phases: two-wheelers, services, industrial, marine and aviation, rail, exhibits, separately tagged assets, and any approved external fits. The full catalog stays in `TEVY-VEHICLE-INVENTORY.csv`; being listed does not make an asset playable.

## Seven-vehicle mobility QA preview

The next three vehicle systems are implemented together in the native Godot checkout, but do not spawn in normal free roam. Start with the opt-in flag below and use the **M** Atlas entries prefixed **QA** to reach each ride. Press **F** beside it. All QA flags isolate saves and settings from the normal game. No jobs are required.

| Venue | Playable Tevy model | Verified behavior |
| --- | --- | --- |
| Basantapur arrival road | City Bicycle | Grounded board, steer, brake and dry dismount; 5.84 m controlled first ride. |
| Pinecrest trailhead | Mountain Bicycle | Grounded board, steer, brake and dry dismount; 7.62 m. |
| Sunport west of Food Row | Motor Scooter | Grounded board, steer, brake and dry dismount; 10.57 m. |
| Pinecrest lower approach | Dirt Bike | Grounded board, steer, brake and dry dismount; 14.07 m. |
| Basantapur dock | Flat-Bottomed Boat | 9.07 m, turn, brake, reverse to the dock, dry deck exit. |
| Sunport East Marina | Personal Watercraft | 9.10 m, turn, brake, reverse to the dock, dry deck exit. |
| Palm Airfield shoulder | Light Aircraft | Board, taxi onto the runway, climb by 15 m and bank through a circuit, land and brake, then exit on land. |

The two-wheelers use an articulated rider, terrain-following tyres and separate pedal/scooter/motorbike pacing. Press W to pedal or accelerate, A/D to steer, and Space to brake; F dismounts safely once stopped. The small boats retain existing marine controls and add distinct speeds and draft checks; player seating animation is not included. In the light aircraft use W/S to change power, A/D to turn, Space/Ctrl to pitch, and Shift to brake on the ground. The plane pilot is an arcade trial, not a full flight model.

```sh
/Applications/Godot.app/Contents/MacOS/Godot --path . -- --fleet-mobility-qa
```

Integrated smoke: `tests/fleet_mobility_integration.gd` with `-- --fleet-mobility-qa --no-prewarm`. Each separate handling test is in `tests/twowheel_pilot_live.gd` (with `--qa-twowheel`), `tests/fleet_water_live.gd` and `tests/fleet_plane_live.gd` (with `--qa-first-job --qa-north --qa-graphics`). Plain launch was tested with all three optional modules absent; the existing car access test and all four adjacent-road tests still pass. The seven QA models have pinned Tevy CC0 source metadata and checksum records in the `data` manifests.

Remaining before default enablement: matched 1080p first approach and warm revisit with traffic for each QA location, longer two-wheeler routes, and mixed marine/air traffic and approach sweeps. The complete 139-entry fleet catalog is not implemented.
