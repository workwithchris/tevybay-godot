# Downhill → Godot

Goal: recreate the same Tevy Bay, routes and gameplay in a native Godot build, without modifying the Three.js project or assuming the native build will perform identically in a browser.

| Pass | Scope | Ready when |
| --- | --- | --- |
| 1. Playable baseline | Original Sunport block, astronaut, family sedan, entry/exit and collisions | Native scene starts and input drives the sedan, with dry exits |
| 2. Sunport district | Import the larger harbour slice, fix vehicle steering/braking, add atlas/waypoints and one saved quay delivery | Routes in the slice work; delivery persists; chart shows playable boundary |
| 3. Mainland and streaming | Implemented all six landmasses, 487 sectors, original routes and atlas travel | Grounded arrivals and Civic–Sunport drives pass; close cold-streaming hitches |
| 4. Travel and islands | Native bridges, one speedboat, swimming, and pedestrian ferry verified | Remaining boats, drive-on ferry and shoreline traversal audit |
| 5. Living city | Limited native vehicle and pedestrian pools follow source routes and signal timing | Full intersection/queue audit and crowd/role parity remain open |
| 6. Game systems | Mission chains, progression, settings, saves, garages, remaining vehicles and islands | Full main flow survives reload; content audit against original mission IDs |
| 7. Visual parity and packaging | Weather, audio and night art; native platform build; separate web decision | Repeat representative routes on target hardware; no claim based on stationary FPS |

Sunport uses the copied source GLBs, collision tags, approximate terrain sampling at two-meter resolution and an intentionally small native driving/animation implementation. The regional survey packages road and coastline data; it is not terrain or gameplay outside the playable bounds. Do not mark unsupported buildings, landmarks or missions “done” just because the chart shows them.
