# Two-wheel pilot (Godot QA)

Run the regular Godot export from the project checkout with `-- --qa-twowheel` for two-wheelers only, or `-- --fleet-mobility-qa` for all mobility tests. They do not spawn during normal free roam. Standard `F` mounts and dismounts when stopped; `W` pedals or throttles; `A/D` steers; `S` slows then creeps backward; `Space` brakes. `R` uses the ordinary safe reset.

| Ride | Start | X/Z |
| --- | --- | --- |
| City bicycle | Basantapur landing, west of heritage courts | 775.0 / -478.5 |
| Mountain bicycle | Pinecrest turnout, west of Ridge Green | -42.5 / -1137.1 |
| Motor scooter | Sunport Harbour, near the van court | -52.3 / -18.4 |
| Dirt bike | Lower Pinecrest approach | -67.4 / -784.6 |

The controller handles lift-free ground motion, bank and lean, wheel rotation, steerable handlebars, cranks and pedals, slope changes and stopped collision-checked dismount. It uses the existing player skeleton, poses hands and feet toward the vehicle contact points, and restores the on-foot animation on exit. Wet grip changes on the existing wetness scalar. Collision and LOD loading are bounded locally: only a nearby asset is requested and distant untouched or moved-away rides retire when out of range. This is an arcade two-wheel controller rather than a falling/ragdoll simulation.

## Verification

```sh
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . \
  --script res://tests/twowheel_pilot_live.gd -- --qa-twowheel --qa-graphics
```

The four on-map scenarios use normal input through the world controller and confirm immediate stopped dismount and reboarding, acceleration, steering, moving-dismount refusal, full braking and clear dry dismount. Distance in those short tests: 5.84 m, 7.62 m, 10.57 m and 14.07 m. A Pinecrest grade check additionally starts from rest uphill, brakes, and rides back down by 0.43 m. Tests disable ambient road traffic to isolate vehicle/terrain behavior; no dedicated two-wheeler traffic, replay, mission integration, mapped trail loop, or rendered FPS benchmark is asserted.

Pinned CC0 Tevy LOD1 URLs, hashes and dimensions are saved in `data/twowheel-assets.json`. Regenerate the import inputs with `node tools/import-twowheel.mjs` and use Godot's normal model import afterward.
