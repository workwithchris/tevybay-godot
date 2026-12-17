# Graphics implementation checklist

Source: [GRAPHICS-GAP-PLAN.md](GRAPHICS-GAP-PLAN.md). Work in order. Each step gets a start update, a tested end update, and matched screenshots or a clip when visual changes warrant one. An implemented feature stays opt-in if its performance or correctness gate fails; record the result and keep working on unblocked steps. Never overwrite the player's saves or replace a running play session.

| Step | Status | Deliverable and evidence |
| --- | --- | --- |
| 0.1 | Captured | Golden-shot harness: eight fixed locations × four states; exact 1920×1080; PNGs, GPU/frame timing, draw calls and texture memory. Baseline: 96 verified PNGs before changing renderer settings. The engine did not expose a usable per-viewport GPU timer on this run; render CPU and present intervals were logged. |
| 0.2 | Implemented / opt-in | FSR2 Quality/Balanced and supported MetalFX Temporal; retain old resolution choices/migrate safely; avoid double temporal AA; compare native render and upscalers. |
| 0.3 | Verified | Add Cinematic preset with settings persistence and engine/renderer fallbacks. Verify existing three presets are unchanged. |
| 1.1 | Implemented / opt-in | Coherent AgX, state-adapted exposure, day/dusk/night/storm grades. Test doorway adaptation and matched stills. |
| 1.2 | Preview tested; follow-ups open | World wetness, terrain puddle/ripple masks, wet-only reflections, GPU rain and splashes, optional cab droplets. Test off/dry/wet and shader cost. |
| 1.3 | Preview tested; follow-ups open | Budgeted light pools/shadows and fades, distant lamp glow, lit facade windows and sign spill, vehicle lamps. Test Civic and Ironhaven at night. |
| 1.4 | Preview tested; follow-ups open | Surface wear atlas and rule-based placement, curb/wall grime, asphalt/paving macro variation. Check bounds and draw budget. |
| 1.5 | Preview tested; follow-ups open | Bounded volumetric fog/cones and local haze, clear-weather fallback. Verify fog/night and sunset shots. |
| 2.1 | Preview tested; engine leak isolated; budget open | Limited local reflection probes first, then Cinematic SDFGI candidate; measure first-draw and probe refresh hitches. Lightmaps intentionally excluded for the dynamic clock. |
| 2.2 | Sedan and façade detail tested; coverage open | Body clearcoat and wet material details, glass/tyres, compatible furniture/facade detail maps, skin and foliage shading; track texture memory. |
| 2.3 | Waves, shore detail and marine QA passed; opaque water open | Evaluate opaque water candidate, visual wave displacement synchronized with craft/swim, wakes, shore wash and caustics. Keep current water if marine regressions appear. |
| 3.1 | Culling and 12 Civic skyline tiles tested; map-wide HLOD open | Building occluders, per-class draw distances and baked skyline/proxy HLOD before expanding density. |
| 3.2 | Groundcover, Tevy foliage wind and far models tested | Instanced grass and weeds, wind on tree foliage, far impostors and suitable palms; measure separate close/far budgets. |
| 3.3 | Ambient layers tested; Civic density target open | Prop scatter and ambient motion, distant crowd impostor/VAT candidate; preserve existing traffic budgets. |
| 4.1 | Clock, volume preview and shadow checks passed | Continuous 24-minute clock and T phase skip, cloud layers and cloud shadows, measured low-cost fallback. |
| 4.2 | Photo mode and sedan cab tested; wider interiors/post open | Photo mode without replacing the existing performance key, camera feel, lens/grade/DOF and experimental Cinematic motion blur. Test on/off/restore. |
| 5.x | Human sprint, swim and bike preview tested; full art open | Licensed human character candidate, outfit variants, animation retarget and foot placement; keep current character until the new model and ride rigs pass. |
| Release | High and light preview pass; Ultra/Cinematic gates open | Real 1080p M2 comparison; checkpoint Performance no regression, High/Ultra ~60 FPS, p99 ≤22 ms, warm worst ≤50 ms, first-streaming worst ≤100 ms. Report any unpassed targets or opt-in features explicitly. |

Performance figures from fixed camera shots are not a substitute for live traffic-on traversal. Use the existing vehicle, water, and camera smoke tests as regression coverage. Run the full FPS benchmark after all planned implementation passes, not between visual steps.


## Step 0.2 measurements

Apple M2 / Metal, Ultra, exact 1920 × 1080 output, rain at night with traffic. Values are single matched-route observations; none certify locked 60 FPS.

| Resolve | First FPS / p99 / worst | Return FPS / p99 / worst |
| --- | --- | --- |
| FSR 2 Quality 67% | 51.36 / 30.52 ms / 1416.58 ms | 60.00 / 18.77 ms / 26.65 ms |
| FSR 2 Balanced 59% | 58.39 / 34.20 ms / 69.40 ms | 51.48 / 27.26 ms / 33.10 ms |
| MetalFX Temporal 67% | 56.47 / 31.78 ms / 53.08 ms | 60.01 / 20.00 ms / 27.97 ms |

Existing settings still map 0/1/2 to 70/85/100%. FSR 2 and MetalFX are explicit opt-in choices; no automatic promotion after first-pass misses. Godot's [Viewport documentation](https://docs.godotengine.org/en/stable/classes/class_viewport.html) describes built-in mip bias and resolve compatibility. MetalFX availability is checked against the installed renderer and device limit; unsupported selections fall back.


## Step 1.1 measurements

Four 32³ LUTs loaded correctly, fixed-view rainy-night exposure settled, and switching to Performance restored its original grade and camera attributes. Tested matched Food Row and Civic views. Optional Ultra grade test at exact 1080p with traffic: 56.63 / 57.45 FPS, p99 32.31 / 23.57 ms, worst 40.50 / 31.09 ms (out / return). The target did not pass; grading is opt-in on Cinematic or with `--graphics-grade-qa`. No new grading is forced on existing presets. A full bright-to-occluded doorway test remains open.

## Step 1.2 results

World-space puddles, ripple flipbook and wet-only SSR are implemented on the opt-in Cinematic path or `--graphics-wet-qa`. QA confirmed pools build over 20 s, dry over 60 s, drop rings stop with rain, SSR switches off once dry, and Performance restores the old path. A separate `--graphics-rain-qa` layer rendered GPU rain with 256 px local collision and splash sub-emission. The existing CPU rain remains the default. The wet 1080p Ultra drive did not pass the overall pacing target. Per-pass GPU timing is unavailable on this Metal setup, so the +1.5 ms GPU allocation is not certified. Reflection probes are due in 2.1; windshield droplets must wait for a real hood/cab camera in 4.2, and the GPU particle pilot still requires its own moving benchmark.

## Step 1.3 results

Cinematic or `--graphics-night-qa` enables the expanded lamp pool, one instanced halo bank, projected beam shape, two named office glazing materials, shop spill, the player's brake/headlight treatment, and two grounded Ironhaven work lights. QA observed 18 nearby Civic lights in Cinematic, one shadow caster, and a successful return to the normal five-light Performance system. Civic and Ironhaven both rendered at the matched 1080p rain-night pose. The traffic-on Ultra candidate run before the minor Ironhaven/cookie refinement was 54.51 / 55.79 FPS, p99 24.58 / 21.83 ms, worst 32.98 / 34.18 ms; it did not meet the Ultra release target. Broad per-window occupancy masks, 25% Ironhaven window coverage, interior mapping, and background traffic lights remain open. The +1 ms GPU budget could not be certified from the Metal viewport timer.

## Step 1.4 results

The atlas contains 16 original procedural wear cells with albedo, normal and roughness/metal inputs. Stable road-graph placement produced 1,752 sites in 254 sectors. The Civic QA view mounted 35 decals, excluded vehicles using a dedicated receiver layer, and preserved the existing road collider. The ground macro variation, authored Civic spots and scanned road placement stay opt-in. The 1080p Ultra traffic run averaged 58.75/59.72 FPS with p99 22.61/19.64 ms and worst 47.52/33.22 ms (out/return). Wall-base grime and area-by-area cosmetic placement remain open. The +0.6 ms GPU sub-budget is not certified.

## Step 1.5 results

The opt-in local fog pass adds light scattering and small surveyed mist volumes while retaining long-range fog. The dry/clear and Performance tests shut the volumetric pass off; the harbour test created two near-local fog volumes. A blocked harbour baseline camera was corrected, recaptured in all 12 combinations with all candidates off, and the full 96-image set was revalidated. The matched Ultra rain drive averaged 57.07 / 57.95 FPS, p99 22.59 / 20.50 ms, and max 44.16 / 33.95 ms. The +1.2 ms GPU sub-budget was not certified; a fully tuned sunset shaft and wet headlamp-cone review are still open.


## Step 2.1 results

Six authored probe sites, a two-probe cap, staggered one-shot refresh and a driving-speed guard were implemented. Separate Cinematic SDFGI smoke rendered and restored. The local probe test passed its scheduling and fallback checks but emitted a Metal shutdown warning about seven Texture RIDs; do not enable it for High/Ultra by default. Per-capture GPU cost and first-draw timing are not certified.


## Step 2.2 results

The opt-in finish targets named paint, glass and tyre materials on eligible vehicles and preserves imported texture maps and UVs. The atlased off-road body is intentionally not touched. Native Metal QA verified 26 sedan surface overrides, wet/dry response and restoration to exact original surface overrides in Performance. Rainy Ultra 1080p with traffic averaged 58.41 / 59.38 FPS, p99 23.41 / 22.07 ms, worst 41.05 / 39.67 ms. Keep opt-in. Paint microflakes, dirt masks, rain beading, cabin depth work, facade detail maps, broader HD coverage, leaves, skin, and a verified texture-memory measurement remain open.


## Step 2.3 results

The opt-in water candidate replaces the near plane with a 2 m displacement grid and flat horizon skirt. Four bounded wave modes share phase and height with the speedboat, swimmer visuals and underway ferry. Procedural stern foam uses at most two sources; the original depth wash and underwater view remain. The Metal visual smoke moved the speedboat 17.54 m, verified water and hull sampling, checked the flat horizon, ferry berth height and restoration; the separate movie drove it 39.07 m. Real Sunport and Palm sectors passed both sedan/ferry directions with wave-height injection, and Metal testing confirmed no-jump exits at Basantapur, Saltwick and east Ironhaven (west approach remains blocked). The driver remains opt-in. Opaque/depth SSR, persistent stamped wake trails, shore foam textures, caustics and the +1 ms GPU gate remain open. Movie Maker logged shutdown resource warnings after finalizing the playable recording; the regular visual test exited cleanly.


## Step 3.1 results

The opt-in streaming pilot adds inset occluders only inside an allowlist of opaque building shells and range-fades selected prop meshes without changing their colliders. Civic Metal QA found 20 occluders, 118 distance-limited mesh surfaces, at most six cores in a single sector, and 182 colliders before and after restore. The 1080p Ultra rainy traffic drive averaged 58.63 / 59.72 FPS; p99 22.47 / 20.27 ms, worst 36.31 / 33.61 ms. Not a certified FPS improvement without a matched draw-call control or a first-pass p99 within 22 ms. Sky proxies, atlas-backed HLOD baking, map-wide model classifications and a larger streaming radius remain open.


## Step 3.2 results

Offline sampling uses the actual active sector variants' grass triangles, slope and altitude checks, and building collider setbacks. Two original Tevy grass assets share two instanced batches per sector; preview streams at most five sectors with varying patches and recycled materials, animates blade tips with weather, and has no new physics bodies. Pinecrest Metal QA verified 480 instances, 45 sampled model-bottom contacts, and completely restored Performance. Published a matched after/before view. Full-rate close catchment, tree canopy-specific wind, palms, far-tree impostors and measured GPU budget remain open.


## Step 3.3 results

At both Sunport and Palm, the opt-in ambient-life preview uses one instanced mesh for seven gulls, with flaps and glides, and hides the flock at night, in heavy rain, or away from the two harbours. Metal QA verified both sites, the weather gate, and Performance restore; all 41 traffic and 112 pedestrian routes were unchanged. Systemic prop scatter, flag/awning motion, steam, crowd VAT and the Civic density acceptance remain open.


## Step 4.1 results

The opt-in 24-minute day reuses the existing sky with separate dawn/day/dusk/night skips on T, continuous sun/moon directions and coarse dual-layer cloud drift. The preview feeds intended local time to pedestrian schedules. The night descent can temporarily fix the clock and restores the prior time afterward. Native QA verified four matched harbour photos, clock progression, cloud movement, T cycling and the baseline day/night toggle on Performance. Half-resolution raymarched cloud volumes, cloud shadows, mission replay testing with the new clock and GPU certification remain open.


## Step 4.2 results

F8 opens a paused free camera without taking P from the performance counter. Photo controls include mouse look, camera movement, height, zoom, depth of field, exposure and supported clock phases. K saves a clean PNG with HUD and photo controls hidden. The native Metal test exercised the real hotkeys and verified photo effects, file capture and exact restoration of camera resource, clock, controls and HUD. Cinematic adds a small on-road FOV lift at speed. Motion blur, compositor effects, lens flare, alternate in-cab camera and windshield droplets remain open.


## Step 5 results

Imported the pinned [Tevy Casual Walker v1](https://tevy.dev/models/casual-walker) under CC0-1.0 with source/converted hashes and retained original texture maps. The high-detail human is QA-only: normal launches still use the astronaut. Metal QA verified native idle/walk on the imported 55-bone rig, a 5.62 m normal-control walk on the Tidewalk, unchanged player collider, fallback to the original appearance when leaving dry play, and an unchanged regular launch. The preview test emitted one ObjectDB shutdown warning. True run/swim/ride animations, retargeting, foot IK, eye/hair/skin work and outfit variants are not yet certified.


## Combined release check

Exact 1920×1080 at 100% render scale, Apple M2 8 GB / Metal, same rainy Sunport–Civic drive with traffic. Numbers do not cover startup-to-control cold caches, all districts, or Windows.

| Preset | First FPS / p99 / worst | Return FPS / p99 / worst |
| --- | --- | --- |
| Performance | 60.03 / 19.09 ms / 35.52 ms | 60.01 / 19.13 ms / 33.97 ms |
| High | 60.03 / 18.07 ms / 34.91 ms | 59.91 / 18.77 ms / 35.78 ms |
| Ultra | 58.85 / 22.83 ms / 43.26 ms | 59.86 / 18.77 ms / 28.07 ms |
| Cinematic | 46.17 / 33.34 ms / 54.83 ms | 44.86 / 25.80 ms / 52.84 ms |

High and Performance were at target on this route. Ultra missed only first-route p99. Combined Cinematic is visual-preview quality, not a 60 FPS preset. All drives completed. No frame exceeded 100 ms, but the route starts after prewarm. Prioritize an A/B isolation run before changing shader default weights.

### Cinematic cost isolation and budget candidate

All samples use the same 1080p rain-night traffic route, one down/back pair per configuration. FPS below is first / return; values are observed, not a controlled per-effect GPU timing.

| Candidate | FPS | p99 | Worst |
| --- | --- | --- | --- |
| Full Cinematic | 46.17 / 44.86 | 33.34 / 25.80 ms | 54.83 / 52.84 ms |
| Wet preview off | 49.73 / 49.44 | 34.81 / 23.97 ms | 45.19 / 50.66 ms |
| Volumetric fog off | 48.77 / 47.39 | 35.92 / 24.71 ms | 41.77 / 38.21 ms |
| Local probes off | 46.51 / 44.94 | 33.54 / 26.22 ms | 42.11 / 57.82 ms |
| Culling preview off | 46.40 / 44.98 | 34.26 / 29.25 ms | 52.86 / 51.52 ms |
| Continuous clock off | 47.10 / 46.46 | 32.46 / 25.08 ms | 42.07 / 43.10 ms |
| Budget candidate, native render | 51.57 / 51.04 | 33.72 / 24.20 ms | 42.67 / 48.94 ms |

`--graphics-cine-budget-qa` keeps puddles and ripples, limits screen-space rays to low speeds and halves the volume grid work roughly, while retaining lightweight weather fog at longer range. This candidate did not hit 60 and is not the default. Compare output-native temporal upscalers next and preserve a native control rather than passing a scaled run as a true native run.

### Temporal resolve on the budgeted Cinematic preview

Both cases output 1920×1080 but render internally at 67% before temporal reconstruction. FSR 2 Quality ran 59.50 / 59.81 FPS (first / return), p99 27.43 / 19.27 ms, worst 37.11 / 35.51 ms. MetalFX Temporal ran 50.61 / 59.80 FPS, p99 30.62 / 22.14 ms, worst **1697.61** / 57.44 ms; the first leg hit one visible stall. Neither upscaler is promoted. The most promising optional candidate is budgeted Cinematic with FSR 2 Quality, but the untouched High preset remains the recommendation on this hardware.

### First-pass trace and rejected atlas scheduler

`--pace-diagnostics` records slow frames with position, current sector, draw calls, sector waiting and attach time, HD texture backlog, fog and SSR state. A traced MetalFX rerun did not reproduce the 1.7 s stall (35.03 / 53.50 ms worst, 23.61 / 21.30 ms p99). The early slow frames showed 1.8k–2.5k draw calls, active volume fog and ~34–121 HD jobs with no pending sector attach. These correlations do not establish a cause. The experimental slower atlas schedule spread jobs further into the route but worsened budgeted Cinematic FSR 2 first passage from 27.43 to 32.21 ms p99 (longest 66.15 ms); the change was removed. Use repeatable cold/warm profiling against the existing upload schedule and inspect first-draw and GPU effects before another change.


### Step 1.1 awning follow-up

Surveyed the native Food Row stall: its current solid box does not leave player-width clearance under the roof lip, so the controlled normal-input walk used the actual open Civic shop awning. The player walked from X 74.38 to 76.68 at Z −135.56 in both passes. A head-height survey camera used the same gameplay exposure attributes and matched framing. Under-cover sample luma differed by .00010 at dusk and .00001 on the rainy night after a ±16.6° camera turn and return. No lasting exposure shift was observed at this site. The literal Food Row route remains an exception until its collision is reviewed; no collider was changed.

### Step 1.2 moving GPU rain comparison

Matched native 1080p Ultra, wet-road effect on, same rainy traffic route. CPU rain: 54.55 / 53.77 FPS, p99 22.76 / 22.04 ms, worst 41.70 / 33.86 ms. GPU rain: 54.38 / 53.61 FPS, p99 22.40 / 21.64 ms, worst 40.25 / 33.03 ms. Both drives passed; no >50 ms gaps. The fuller GPU drops and collision splashes had comparable cost to CPU rain but did not close the overall Ultra release gate. Leave shader preview opt-in. Windshield remains blocked on a real in-cab view.

### Step 1.3 existing window-emission atlas follow-up

Baked three deterministic occupancy atlases each for the original office and apartment window UVs. The baker found 41 office and 80 apartment luminous islands eligible for variation, preserved small red marker lights, and never lit a dark texel. Bounded copy-per-style materials share textures, vary by building position, follow dusk, and restore on Performance. Metal QA exercised actual office and apartment sectors and verified no extra fixtures. This remains `--graphics-windows-qa`; no claim of map-wide window coverage or the Ironhaven target. Interiors and lighting other facade families remain open.

### Step 1.4 wall-base follow-up

Two narrow mineral-wear patches now use the Civic corner shop's surveyed siding position and a dedicated storefront receiver. The live toggle verified the patches project into the west facade, 59 sedan surfaces are excluded, and existing collider counts and material layers restore. Matched screenshots were reviewed. The trial remains under `--graphics-wall-qa`; a map-wide authored wall wear pass is still open.

### Step 1.5 dusk and headlight follow-up

Checked dusk scattering against real Sunport structures and a wet Civic road angle with volume fog off/on. The opt-in night setup gives the player's pair a more useful light patch and allows only one beam to cast shadows. Native QA confirmed the visible rainy-night beam, dusk scattering, disabled volume fallback and restoration of original lamp energy on Performance. The side-by-side capture shows the road patch in both cases and the extra air scattering only in the last shot. The earlier native 1080p gate remains open; GPU timings and cross-district shafts are not certified.

## Continue from here

- Keep regular High unchanged. For the tested lighter visual setup, run Bash on tools/play-light-visuals.sh inside the Godot project and select **High + Native (100%)** in G → Settings. Use V twice from the distant chase camera while driving the family sedan to enter the cab.
- The recurring Civic return stall was isolated to re-instantiating the parked estate car and removed in the tested reuse candidate. Keep --fleet-estate-reuse-qa optional until ordinary launch/shutdown, cache ownership and repeated route checks are clear. The next pacing bottleneck is the full preview's first traversal, still ~28.9 ms p99 despite clean returns. Capture first-draw/HD queues around the northbound departure before changing quality.
- Complete remaining broad art/design items: renderer-level reflection release and richer water reflection/wake support, more authored façade/prop/crowd coverage, wider interiors/post, human eye/hair/skin and moving foot locks. Current release flow remains an optional source checkpoint, not a Godot build export or publish. Keep final benchmark after implementation/functional QA in each pass.

## Dec 17 final benchmark for this pass

Apple M2 MacBook Pro, Metal Forward+, output **1920×1080**, rainy Sunport → Civic → Sunport with normal traffic. Each row is a fresh Godot process and first traversal plus return after regular startup prewarm. No capture during sampled legs. The FSR 2 rows reconstruct to 1080p from 67% internal resolution, not native rendering. This is one matched road section, not map-wide or Windows certification.

| Configuration | First FPS / p99 / longest | Return FPS / p99 / longest |
| --- | --- | --- |
| Performance, native | 60.12 / 19.22 / 34.43 ms | 60.00 / 18.65 / 33.35 ms |
| High, native | 60.02 / 18.64 / 33.51 ms | 60.00 / 18.47 / 35.54 ms |
| Ultra, native | 57.44 / 24.87 / 39.29 ms | 58.73 / 20.10 / 33.87 ms |
| Cinematic, native | 44.88 / 33.31 / 54.96 ms | 43.81 / 28.74 / 58.34 ms |
| Complete tested preview stack, native Cinematic | 42.31 / 47.56 / 73.70 ms | 41.61 / 27.71 / 123.16 ms |
| Full preview, budgeted Cinematic + FSR 2 Q | 58.66 / 32.08 / 70.53 ms | 59.41 / 21.09 / 111.77 ms |
| Lighter High preview, native (first pass) | 59.92 / 19.25 / 33.43 ms | 60.01 / 18.01 / 36.33 ms |
| Lighter High preview, native (repeat) | 59.89 / 18.84 / 32.73 ms | 60.00 / 18.11 / 37.28 ms |
| Full preview / FSR 2, original flat cloud layer | 59.39 / 28.45 / 35.79 ms | 59.32 / 22.01 / 97.80 ms |
| Above, also without skyline | 59.30 / 28.76 / 83.75 ms | 59.70 / 18.31 / 75.25 ms |
| Flat cloud layer, with skyline but without crowds | 59.78 / 23.62 / 35.64 ms | 59.61 / 19.89 / 100.34 ms |
| Flat clouds/no skyline, also without local probes | 57.68 / 34.87 / 228.95 ms | 59.54 / 19.87 / 111.36 ms |
| Flat clouds/no skyline, also without road wear | 59.50 / 27.79 / 36.25 ms | 59.60 / 19.64 / 76.21 ms |

Use **lighter High** for this Mac: façade/paint improvements, animated shallow water, distant trees/banners and sedan cab; the expensive additions remain separately opt-in. The lighter setup averaged about 60 twice and stayed under the pacing thresholds. Ultra did not pass the first-leg pacing target. The full preview did not pass pacing even with upscaling. Turning off volumetric clouds and then the skyline shortened the observed return pause on these single screening runs but did not remove it and does not establish cause. Removing crowds, local probes or dynamic road wear in each screening configuration did not eliminate the same return hitch. Next instrument the runtime phases around X 65.8, Z −106 to −109 and distinguish game tick cost from Metal render/driver work before tuning again. Largest sampled texture counter across all configurations was about 672 MB on this route; that is a renderer counter at sampled frames, not a peak GPU allocation or whole-map memory result.

The registered activity has separate photos/clips of real scenes. Reproduce the six main trials with Bash on tools/run_graphics_release_check.sh after closing other game windows. Present cadence was capped near 60; the test does not measure uncapped maximum FPS.


### Civic hitch isolated and removed in a bounded candidate

The first detailed trace put 68.18 ms of one 107 ms return frame into the traffic/pedestrian/vehicle update window; the split trace put 34.12 ms into the fleet path, not traffic, pedestrians, parked grounding, or sector loading. The matched comparison confirmed that the estate car mounted twice and the second mount consumed 65.59 ms at X 65.8, Z −107.5. Optional --fleet-estate-reuse-qa caches just that unclaimed estate. The cached car is hidden and non-colliding, and normal gameplay cannot interact with it until it returns. Live lifecycle QA verified the exact same body, unchanged transform and restored collision, plus a user-driven car left alone. That targeted lifecycle script emitted one generic ObjectDB warning at exit; the two route runs did not report that warning, so keep the fix opt-in pending normal launch/shutdown certification.

| Quick matched A/B and final repeat, FSR 2 Q 1080p output | First FPS / p99 / longest | Return FPS / p99 / longest |
| --- | --- | --- |
| Flat clouds/no skyline, estate rebuilt (control) | 59.80 / 27.03 / 49.85 ms | 59.32 / 20.65 / 110.76 ms |
| Identical settings, estate reused | 59.56 / 28.89 / 44.83 ms | 60.01 / 20.22 / 35.68 ms |
| All visual previews on, estate reused | 59.53 / 28.91 / 45.42 ms | 59.81 / 20.93 / 40.82 ms |

Both reuse runs showed one initial estate mount and one cached resumption; no frame exceeded 50 ms on either leg. The full preview's first-leg p99 still exceeds 22 ms. Do not describe it as a locked 60 FPS preset. The lighter High launcher remains the recommended play setup.
