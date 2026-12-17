# Tevy Bay: graphics gap plan (benchmark: GTA 6)

This is a plan. It does not change the running game. It compares the current Forward+ / Metal build with the look of GTA 6 as shown in Rockstar's public trailers and screenshots, lists the gaps that matter most, and explains how to close each one in Godot 4.7 on the target machine (M2 MacBook Pro, 8 GB).

**Be clear about the target.** GTA 6 uses a custom engine, hardware ray tracing, a very large art team and console-specific optimization. We will not match it. The goal is to close the gaps a player notices in the first ten seconds: flat lighting, dry and clean surfaces, empty streets, weak night scenes, and plastic-looking materials. The work should stay within the existing preset system and the established M2 performance gates.

---

## 1. Where the build is today (audited from code and `preview/`)

| Area | Current state | Source |
| --- | --- | --- |
| Renderer | Forward+ on Metal, 1280×720 window, MSAA off. Mobile uses Compatibility. | `project.godot` |
| Presets | Performance / High / Ultra (0–2) plus 3D scale 70/85/100%. | `native_graphics.gd`, `native_settings.gd` |
| AA / upscaling | FXAA, or TAA on Ultra. No FSR2/MetalFX. | `native_graphics.gd:28-29` |
| Tonemap / exposure | AgX, fixed exposure 1.13, small saturation/contrast lift. No auto exposure, no LUT. | `native_graphics.gd:31-35` |
| Global illumination | None. Sky ambient (0.62 contribution) + SSAO (High) + SSIL (Ultra). No probes, SDFGI, VoxelGI or lightmaps. | `native_graphics.gd`, `visual_direction.gd:89-92` |
| Reflections | Sky only. SSR **disabled** for cost on Metal. No reflection probes. | `native_graphics.gd:44` |
| Shadows | One directional light, 2–4 splits, 70–115 m, PCSS on Ultra. Street lamps: one shadowed spot at most. | `native_graphics.gd:50-62`, `street_lighting.gd` |
| Night lighting | **5** pooled street spotlights near the player + 4 harbour omnis + sedan headlamps. Some facade emission. No lit windows. | `street_lighting.gd:3`, `world_weather.gd` |
| Atmosphere | Depth fog + aerial perspective. No volumetric fog, no light shafts. | `world_weather.gd:153-171` |
| Sky | Custom analytic sky; clouds are 2D value noise on a plane, static. | `tevy_coastal_sky.gdshader` |
| Water | Normals only (no displaced surface), depth-tinted, alpha-blended, procedural foam. Alpha blending excludes it from SSR. | `coastline_realism.gdshader` |
| Wet weather | Roughness/albedo darken; 144 CPU rain quads around the camera. No puddles, splashes, ripples or droplets. | `visual_direction.gd:140-143`, `world_weather.gd:90` |
| Ground | `terrain_finish.gdshader`: tiled 1K maps, a second rotated sample on meadow. No decals, wear, cracks, oil stains, tyre marks or kerb grime. | `world/terrain_finish.gdshader` |
| Textures | Of ~1,760 PNGs: 607 at 256 px, 355 at 128 px, 369 at 512 px, 157 at 1K, 33 at 2K. HD swap streams up to 2K for 43 model families on Ultra. | `assets/`, `model_texture_quality.gd` |
| Vegetation | Individual tree GLBs (scots pine, olive). No grass, ground cover, wind or impostors. | `assets/` |
| People / cars | Placeholder astronaut player; skinned ambient walkers; car paint is a standard material (no clearcoat or flakes). | `ambient_people.gd`, `preview/Sunport-Rain.jpg` |
| Post | Glow (High+). No motion blur, DOF, lens effects, grain or colour LUT. | `native_graphics.gd:45-49` |
| Culling / LOD | Sector streaming (100 m units, radius 2), mesh LOD threshold. No occlusion culling, HLOD or `visibility_range`. | `world_stream.gd` |

The screenshots in `preview/Graphics/` and `preview/Sunport-Rain.jpg` confirm what the table suggests. The image is clean and readable, but surfaces look new and dry, shadows do not pick up bounce light, the streets are sparse, and the rain scene has no reflections.

---

## 2. Gap analysis: GTA 6 vs Tevy Bay

Ranked by **visual payoff ÷ cost** on the M2. "Impact" means how strongly a player notices the gap.

| # | Gap | What GTA 6 shows | Tevy today | Impact | Cost on M2 | Phase |
| --- | --- | --- | --- | --- | --- | --- |
| G1 | Wet surfaces & reflections | Mirror-like puddles, streaked neon on wet asphalt | Darker, rougher roads only | ★★★★★ | Medium | 1 |
| G2 | Night lighting density | Hundreds of lights, lit windows, signage, light pollution | 5 street spots, unlit windows | ★★★★★ | Low–Med | 1 |
| G3 | Surface storytelling | Grime, cracks, oil stains, tyre marks, patched asphalt, litter | Uniform tiled materials | ★★★★★ | Low | 1 |
| G4 | Exposure & grade | Strong HDR adaptation and a cinematic Florida palette | Fixed exposure, no LUT | ★★★★ | Very low | 1 |
| G5 | Atmosphere / volumetrics | Humid haze, god rays, headlight cones in mist | Flat depth fog | ★★★★ | Medium | 1 |
| G6 | Bounce light (GI) | RTGI: coloured bounce, soft indirect shadows | Sky ambient + SSAO/SSIL | ★★★★★ | High | 2 |
| G7 | Material fidelity | Clearcoat car paint, skin SSS, wet cloth, glass | Generic PBR, mostly 256–512 px textures | ★★★★ | Medium | 2 |
| G8 | Water | Displaced waves, wakes, foam, reflections, caustics | Normal-only, alpha-blended, no SSR | ★★★★ | Medium | 2 |
| G9 | Density: foliage, props, crowds | Dense palms/grass in wind, crowded sidewalks, traffic | Sparse props, no grass, few walkers | ★★★★★ | High | 3 |
| G10 | Draw distance & skyline | Detailed skyline to the horizon | Fog hides the 300–400 m edge | ★★★ | Medium | 3 |
| G11 | Sky & clouds | Volumetric cumulus, dynamic time of day | 2D noise clouds, binary day/night toggle | ★★★ | Medium | 4 |
| G12 | Camera & post | Per-object motion blur, DOF, lens flare, film grain | None | ★★★ | Low–Med | 4 |
| G13 | Characters | Photoreal faces, hair, cloth | Astronaut placeholder | ★★★★ | Art-bound | 5 |
| G14 | Upscaling / image stability | Reconstructed 4K, stable thin geometry | TAA or FXAA at native scale | ★★★ | Low | 0 |

**Rules for every item:** it must be gated by a preset, measured on the M2 at 1080p, and leave the **Performance** preset no slower than today.

---

## 3. Phase 0: groundwork (do this first)

### 0.1 Golden-shot capture harness
Changes need fixed before/after comparisons.

- Extend `tests/native_graphics_live.gd` with `--golden`. It should teleport to 8 fixed camera poses (Sunport quay, Civic Boulevard, Food Row, Saltwick, Pinecrest, the harbour at grazing angle, Ironhaven at night, the bridge), set `weather.index` and `weather.night` for each of {clear day, dusk, rain night, fog}, wait 90 frames, and save PNGs to `preview/Golden/<pose>-<state>-<profile>.png`.
- Log GPU frame time per shot: `RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())` after `RenderingServer.viewport_set_measure_render_time(rid, true)`.
- Commit the baseline images. Every later PR attaches a diff.

### 0.2 Add an upscaler and use the saved GPU time for new effects
Every later phase needs GPU headroom. Upscaling provides it.

```gdscript
# native_settings.gd: replace the 70/85/100 scale with an upscaler choice.
const UPSCALE := ["Native", "FSR 2 Quality", "FSR 2 Balanced", "MetalFX Temporal"]
func apply() -> void:
    var vp := get_viewport()
    match render_choice:
        0: vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR; vp.scaling_3d_scale = 1.0
        1: vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2;     vp.scaling_3d_scale = 0.67
        2: vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2;     vp.scaling_3d_scale = 0.59
        3: vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_METALFX_TEMPORAL; vp.scaling_3d_scale = 0.67
```

- FSR2 and MetalFX Temporal replace TAA. When either is active, set `use_taa=false` and `screen_space_aa=DISABLED` in `native_graphics.gd:28`, otherwise the image is resolved twice and smears.
- Check that `SCALING_3D_MODE_METALFX_TEMPORAL` exists in the installed 4.7 build (`ClassDB.class_get_integer_constant`). If it does not, hide that option.
- Set `vp.texture_mipmap_bias = log2(scale) - 0.0` while upscaling so textures keep native sharpness.
- Migrate the old `render_choice` (0/1/2 = 70/85/100%) in the saved config so existing users keep a similar result.

### 0.3 Add a fourth preset: "Cinematic"
`native_graphics.gd` assumes three profiles (`[0.0,.65,1.0][profile]`, `max_quality := profile==2`). Change it to `profile >= 2` checks and add `profile 3` for features too heavy for Ultra (SDFGI, volumetric clouds, motion blur). Add the entry to `GRAPHICS` / `QUALITY` in `native_settings.gd` and clamp to `0..3`.

**Frame budget (1080p output, 60 fps = 16.6 ms GPU):**

| Pass | Perf | High | Ultra | Cinematic |
| --- | --- | --- | --- | --- |
| Base scene + shadows | 7 | 8 | 9 | 9 |
| SSAO/SSIL | – | 0.8 | 1.6 | 1.6 |
| SSR (wet only) | – | – | 1.2 | 1.5 |
| Volumetric fog | – | 0.8 | 1.2 | 1.5 |
| Decals + extra lights | 0.3 | 0.6 | 0.9 | 1.0 |
| GI (probes / SDFGI) | – | 0.2 | 0.4 | 2.5 |
| Upscale + post | 0.3 | 0.6 | 0.8 | 1.5 |
| **Target** | ≤ 9 | ≤ 12 | ≤ 15 | 30 fps ok |

These are allocations to measure against, not measured values.

---

## 4. Phase 1: largest visible gains at low cost

### 1.1 Exposure and colour grade (G4)
**Why:** most of GTA 6's look comes from grading and exposure adaptation, especially going from bright sun into shade or from day into night.

- Add `CameraAttributesPractical` to the `WorldEnvironment` in `sunport.gd:346`:
  ```gdscript
  var cam_attr := CameraAttributesPractical.new()
  cam_attr.auto_exposure_enabled = profile >= 1
  cam_attr.auto_exposure_scale = 0.42
  cam_attr.auto_exposure_speed = 0.6          # ~1.5 s adaptation, like an eye
  cam_attr.auto_exposure_min_sensitivity = 80  # stops night from being lifted to grey
  cam_attr.auto_exposure_max_sensitivity = 1100
  world_env.camera_attributes = cam_attr
  ```
  Clamp the minimum sensitivity at night so dark scenes stay dark and lit areas stand out. Without that clamp, auto exposure flattens the night.
- **LUT grade:** add `assets/grade/tevy_day.png`, `tevy_dusk.png`, `tevy_night.png`, `tevy_storm.png` (each a 32³ strip LUT, 1024×32). Author them in Resolve, Photoshop or Krita on top of golden-shot captures. Load them as `Texture3D` (import as "Texture3D", 32 horizontal slices), then set `env.adjustment_color_correction`. `world_weather.update()` already computes `nb`, `dusk` and `foggy`. Use those values to cross-fade, either with two environments (cheap) or by setting the LUT in steps when the state changes, because Godot cannot blend two LUTs natively. The cross-fade can also be a `CompositorEffect` that samples two LUTs (Phase 4).
- Remove the hand-tuned `adjustment_saturation/contrast` after the LUTs exist so there is only one source of grading.
- Unify tonemapping. `visual_direction.gd:73` sets FILMIC and `native_graphics.gd:31` then overrides it with AgX. Keep AgX, delete the FILMIC line, and set `tonemap_white` in one place.

**Acceptance:** golden shots at dusk and in rain at night show visible adaptation when walking under the Food Row awning, with no pumping when the camera turns.

### 1.2 Wet world: puddles, ripples and reflections (G1)
GTA 6's most-cited image is the wet street at night. It needs three things together: a puddle mask, near-mirror roughness, and something to reflect.

**a) Puddle mask in `world/terrain_finish.gdshader`**
```glsl
uniform float puddle_amount = 0.0;          // driven by weather.wet (lags rain by ~20 s, dries over ~60 s)
uniform sampler2D puddle_noise : filter_linear_mipmap, repeat_enable; // 512² tileable noise, R = low freq, G = high freq
uniform sampler2D ripple_normal : hint_normal, filter_linear_mipmap, repeat_enable; // 4×4 flipbook of rain-drop rings

// in fragment(), after damp:
vec2 n = texture(puddle_noise, p * 0.035).rg;
float hollow = n.r * 0.8 + n.g * 0.2;
float flat_ground = smoothstep(0.96, 0.995, grade);          // puddles only on level ground
float puddle = smoothstep(1.0 - puddle_amount * 0.55, 1.0 - puddle_amount * 0.55 + 0.08, hollow) * flat_ground * (1.0 - natural);
ROUGHNESS = mix(ROUGHNESS, 0.03, puddle);
ALBEDO = mix(ALBEDO, ALBEDO * 0.55, puddle);                   // water darkens the surface under it
// flatten the asphalt normal inside the puddle, then add animated drop rings
float frame = floor(mod(TIME * 24.0, 16.0));
vec2 cell = vec2(mod(frame, 4.0), floor(frame / 4.0)) * 0.25;
vec3 rip = texture(ripple_normal, fract(p * 0.6) * 0.25 + cell).rgb;
NORMAL_MAP = mix(NORMAL_MAP, mix(vec3(0.5, 0.5, 1.0), rip, rain_intensity), puddle);
NORMAL_MAP_DEPTH = mix(NORMAL_MAP_DEPTH, 1.0, puddle);
```
- Add `puddle_amount` and `rain_intensity` next to the existing `wet` uniform. `world_stream.set_finish_maps` already pushes per-surface parameters, so add a `set_weather(wet, puddle, rain)` path there.
- Drive `puddle_amount` with a slower curve than `wet`: puddles form about 20 s after rain starts and dry over about 60 s. Add it in `world_weather.update()` next to `wet`.
- Use the same mask on `asphalt.tres` / `plaza.tres` StandardMaterials by converting them to `ShaderMaterial`s that include the same code, or move all ground onto `terrain_finish` if sectors already share it.
- Ship `assets/fx/puddle_noise.png` and `assets/fx/rain_ripples.png` (generate both with a small Python tool, `tools/bake_rain_fx.py`, using Pillow + numpy: Worley noise for puddles and radial sine rings for ripples).

**b) Something to reflect: SSR, used only when wet**
SSR was disabled for cost. Enable it only when there is wet ground to show it:
```gdscript
# native_graphics.gd / world_weather.update()
env.ssr_enabled = forward and profile >= 2 and weather.wet > 0.15
env.ssr_max_steps = 48 if profile == 3 else 32
env.ssr_fade_in = 0.1
env.ssr_fade_out = 2.5
env.ssr_depth_tolerance = 0.25
```
Set `rendering/environment/screen_space_reflection/roughness_quality = 0` (Disabled) in `project.godot`. Puddles are nearly mirror-smooth, so rough-SSR blur is not needed and costs a lot on Metal.

**c) Reflection probes as the SSR fallback**
SSR misses anything off screen, such as lamp heads above the frame. Place `ReflectionProbe`s per street block (see 2.1). Off-screen lights then reflect from the probe.

**d) Particles: splashes and wet surfaces**
- Replace the `CPUParticles3D` rain in `world_weather.precipitation()` with `GPUParticles3D` (amount 2,500 on Ultra, 800 on High, 144 on Performance, which is today's count).
- Add a `GPUParticlesCollisionHeightField3D` (size 40×20×40, resolution 256, `update_mode = UPDATE_MODE_WHEN_MOVED`, `follow_camera_enabled = true`) under the weather node.
- Rain `ParticleProcessMaterial`: `collision_mode = COLLISION_HIDE_ON_CONTACT`, `sub_emitter_mode = SUB_EMITTER_AT_COLLISION` → a small splash `GPUParticles3D` (4 particles, 0.25 s, white crown flipbook).
- Stretch drops along velocity: `ParticleProcessMaterial` + a material with `billboard_mode = BILLBOARD_PARTICLES`, `particles_anim`, or a custom shader that aligns the quad to `VELOCITY`.
- **Windshield droplets** (in-vehicle camera): a screen-space quad with a droplet normal flipbook that refracts `hint_screen_texture`. Wipers can clear it on a timer. Only show it in first-person or hood camera.

**Acceptance:** the rain-night golden shot at Food Row shows streetlights and shop windows reflected in puddles. GPU cost ≤ +1.5 ms on Ultra. Dry weather costs nothing extra because SSR is off.

### 1.3 Night lights: more of them, plus lit windows (G2)
**a) Raise the light budget.** Forward+ uses clustered lighting, so 5 lights is far below what it can handle.
- `street_lighting.gd`: `MAX_LIGHTS` 5 → 8 / 16 / 28 / 40 per preset. Set `RADIUS` from 72 to 120 on Ultra.
- Give lamps `distance_fade_enabled = true`, `distance_fade_begin = RADIUS-20`, `distance_fade_length = 20` so they fade in instead of popping.
- Shadowed spot lights: 0 / 1 / 2 / 4 per preset, using the existing `update_shadow_slot` logic extended to N slots. Set `rendering/lights_and_shadows/positional_shadow/atlas_size` to 4096 on Ultra (`get_viewport().positional_shadow_atlas_size`).
- Add `light_projector` cookies to street lamps (a soft oval with a darker rim, `assets/fx/lamp_cookie.png`) so the pools of light have shape instead of perfect cones.
- Headlamps: enable `shadow_enabled` on the **player** car's two headlights on High+. Add a red `OmniLight3D` for brake lights when braking (range 4, energy 1.5). Ambient traffic gets emissive-only lamps beyond 30 m, and lights only for the nearest 4 cars.

**b) Fake lights for distance.** Beyond the light radius, draw lamp glow as a `MultiMeshInstance3D` of camera-facing additive sprites at every `data/street-lamps.json` position. This is cheap, gives distant streets their bright dotted look, and suits a coastal town at night.

**c) Lit windows at night.** This change does the most to make the town look inhabited.
- Write `tools/bake_window_masks.py`. For each facade atlas in `visual_direction.FACADES`, detect glazing (low saturation, mid-dark value, or a `glass`/`window` material name in the GLB) and write `<atlas>_windows.png` (R = window mask, G = random per-window ID from connected components).
- Shader patch (a `ShaderMaterial` built from the facade's `StandardMaterial3D` at `prepare_facades()` time, or `material.emission_texture` if the per-window ID is skipped):
  ```glsl
  float id = texture(window_mask, UV).g;
  float on = step(1.0 - occupancy, fract(id * 91.7 + floor(world_seed)));  // ~35–60 % lit
  vec3 warm = mix(vec3(1.0,0.72,0.45), vec3(0.75,0.85,1.0), step(0.8, fract(id*13.1))); // tungsten vs. TV/LED
  EMISSION = texture(window_mask, UV).r * on * warm * night * 2.2;
  ```
  Set `occupancy` from the time of night, with fewer windows lit late at night.
- Add interior mapping on Cinematic only (a parallax cube-map "room" behind each window), from a shared 4×4 atlas of room interiors. It costs a few ALU per pixel and adds a lot of depth.

**d) Signage and neon.** Add emissive sign meshes for Food Row, the diner and the karaoke building, with a `light_energy`-matched `OmniLight3D` (no shadow) so the colour spills onto the pavement. Glow already exists. Lower `glow_hdr_threshold` at night (already done) so signs bloom.

**Acceptance:** the Ironhaven-at-night golden shot shows ≥ 25 % of facade windows lit, a dotted line of lights to the horizon, and coloured light on wet ground. GPU cost ≤ +1 ms Ultra.

### 1.4 Surface storytelling with decals (G3)
GTA 6 streets look used: patched asphalt, oil under parking bays, tyre marks at junctions, gum, drains, kerb grime. The current ground is uniform.

- Build a decal atlas `assets/decals/street_atlas_{albedo,normal,orm}.png` (2K, 4×4 cells). Cells: oil stain ×3, crack ×3, asphalt patch ×2, manhole, drain grate, tyre skid ×2, gum/litter scatter, wet edge, kerb dirt, paint wear. CC0 sources: ambientCG and Poly Haven decals. Record each source in the existing license manifest.
- Use `Decal` nodes (clustered in Forward+). Placement is data-driven so artists do not hand-place thousands of decals:
  - `tools/scatter_decals.py` reads the road graph and lamp data already exported (`data/`), and writes `data/decals/<sector>.json` with `[cell, x, y, z, yaw, w, h]`:
    - oil under every parking bay and bus stop;
    - skid marks at 30 % of junction approaches;
    - manholes every 40–60 m on lane centres; drains at kerbs every 25 m;
    - cracks and patches with Poisson-disc spacing, denser in Saltwick/Ironhaven and lighter in Civic.
  - `world_stream.gd` spawns decals with the sector (pooled) and frees them with it.
- Decal settings: `distance_fade_enabled = true`, `distance_fade_begin = 35/60/90` per preset, `upper_fade/lower_fade` small, `cull_mask` limited to the ground layer so decals do not wrap onto cars and people.
- Cap visible decals per preset: 0 (Perf, optional) / 150 / 350 / 600.
- Add an in-shader **kerb and wall grime** term to the building and kerb materials: darken and roughen within 0.4 m of the ground using world-space Y and an AO channel. It costs nothing in draw calls and removes the "floating clean box" look.
- **Macro variation:** in `terrain_finish.gdshader`, multiply albedo by a very low-frequency world-space noise (period ≈ 80 m, ±8 %) so 1K tiling disappears at distance. The meadow already does something similar; extend it to asphalt and paving.

**Acceptance:** at Civic Boulevard, no texture repeat is visible at 30–100 m, and each block has ≥ 15 decals. ≤ +0.6 ms Ultra.

### 1.5 Volumetric fog, god rays and light cones (G5)
- Enable the built-in froxel fog on High+:
  ```gdscript
  env.volumetric_fog_enabled = forward and profile >= 1
  env.volumetric_fog_density = lerp(0.006, 0.03, foggy)  # coastal humidity
  env.volumetric_fog_albedo = Color(0.88, 0.92, 0.96)
  env.volumetric_fog_anisotropy = 0.55                    # forward scattering = god rays toward the sun
  env.volumetric_fog_length = 96.0 if profile >= 2 else 64.0
  env.volumetric_fog_detail_spread = 2.0
  env.volumetric_fog_ambient_inject = 0.15
  env.volumetric_fog_sky_affect = 0.0
  env.volumetric_fog_temporal_reprojection_enabled = true
  ```
  Keep the depth fog for long distances. Volumetric fog covers only the near 64–96 m.
- Project settings: `rendering/environment/volumetric_fog/volume_size = 64` (High) / `96` (Ultra), `volume_depth = 48/64`.
- Per light: `light_volumetric_fog_energy` = 1.5 for street lamps, 2.0 for headlights, 0 for small fill lights. At night with mist, this produces headlight beams.
- Use `FogVolume`s with a 3D-noise `FogMaterial` (`density_texture`) for local effects: morning harbour mist low over the water, steam from Food Row stalls, dust in Ironhaven. Spawn them with sectors.
- Reconcile this with `visual_direction.island_haze`, which raises fog density near the island. Route it through `volumetric_fog_density` on High+ instead of `fog_density` so the haze is lit by the sun.

**Acceptance:** dusk golden shot facing the sun shows shafts through trees and lamp posts. Fog night shows visible headlight cones. ≤ +1.2 ms Ultra.

---

## 5. Phase 2: lighting and materials

### 2.1 Global illumination (G6)
GTA 6 uses ray-traced GI. In Godot on an M2, use layers instead:

| Preset | GI approach |
| --- | --- |
| Performance | Sky ambient (today) |
| High | + ReflectionProbes (ambient + specular), SSAO |
| Ultra | + SSIL, higher-resolution probes (256 px atlas) with per-district intensity |
| Cinematic | + **SDFGI** (real-time, dynamic, follows the camera) |

**a) Reflection probes per block (High+).** This gives the biggest GI gain per millisecond.
- `tools/` export step: emit `data/probes/<sector>.json` with one probe per street block / plaza (box = block extents + 6 m height, `box_projection = true`), plus one per marina.
- Runtime: spawn `ReflectionProbe` with `update_mode = UPDATE_ONCE`, `ambient_mode = AMBIENT_ENVIRONMENT`, `intensity = 1.0`, `blend_distance = 4`, `max_distance = 200`. Re-trigger updates on day/night and weather changes, staggered by 1 probe every 3 frames so there is no hitch (set `update_mode` back to `ONCE` by toggling `visible`, or recreate the probe).
- Set `rendering/reflections/reflection_atlas/reflection_size = 256` and `reflection_count = 32` in `project.godot`.
- Increase `environment.sky.radiance_size` from 64 to 256 on High+ (`visual_direction.gd:70`). At 64 the sky reflections on cars and windows are visibly low resolution.

**b) SDFGI on Cinematic.**
```gdscript
env.sdfgi_enabled = profile == 3
env.sdfgi_cascades = 4
env.sdfgi_min_cell_size = 0.2
env.sdfgi_use_occlusion = true
env.sdfgi_read_sky_light = true
env.sdfgi_bounce_feedback = 0.5
env.sdfgi_energy = 1.0
```
- `rendering/global_illumination/sdfgi/probe_ray_count = 16` (Metal-friendly), `frames_to_converge = 10`, `frames_to_update_light = 4`.
- **Requirement:** mark static sector meshes `gi_mode = GI_MODE_STATIC` and dynamic actors `GI_MODE_DYNAMIC`/`DISABLED` in `world_stream.gd` when a sector instantiates. Without this, SDFGI voxelizes everything and the cost rises.
- Known risk: SDFGI can leak light at thin walls and is not compatible with moving the world origin. Test the Pinecrest descent at speed for cascade scrolling hitches.

**c) Optional later: baked lightmaps per sector.** Sectors are static `.scn` files, so `LightmapGI` could be baked offline per sector with directional lightmaps for a fixed sun. This is the highest-quality option, but it conflicts with dynamic time of day. Consider it only if the game moves to a fixed set of times. Not recommended now.

**Acceptance:** sunlit plaster bounces warm light into shaded alleys (Ultra via SSIL + probes; Cinematic via SDFGI). Car bodies reflect their surroundings instead of only the sky.

### 2.2 Materials (G7)
**a) Car paint** (largest material gain for a driving game)
- `assets/fleet/` vehicles: at import, find the body material (name contains `body`/`paint`) and replace it with `materials/car_paint.gdshader`:
  ```glsl
  shader_type spatial;
  render_mode diffuse_burley, specular_schlick_ggx;
  uniform vec4 base_color : source_color;
  uniform float metallic_flake = 0.6;
  uniform sampler2D flake_normal : hint_normal, filter_linear_mipmap, repeat_enable; // 256² noise normal
  uniform float flake_scale = 180.0;
  uniform float dirt = 0.0;                 // rises with distance driven, cleared by rain
  uniform float wet = 0.0;
  uniform sampler2D dirt_mask : filter_linear_mipmap; // lower body / wheel-arch gradient baked into UV2 or vertex colour
  void fragment(){
      ALBEDO = base_color.rgb;
      METALLIC = 0.35 * metallic_flake;
      ROUGHNESS = 0.42;                                       // base coat
      NORMAL_MAP = mix(vec3(.5,.5,1.), texture(flake_normal, UV * flake_scale).rgb, .35);
      CLEARCOAT = 1.0;
      CLEARCOAT_ROUGHNESS = mix(0.06, 0.02, wet);
      float d = texture(dirt_mask, UV2).r * dirt;
      ALBEDO = mix(ALBEDO, vec3(.32,.28,.22), d);
      ROUGHNESS = mix(ROUGHNESS, .9, d);
      CLEARCOAT *= 1.0 - d;
  }
  ```
- Add rain beading on Ultra: a droplet normal flipbook masked by up-facing normals (`NORMAL.y` in world space) and multiplied by `wet`.
- Glass: `transparency = ALPHA_DEPTH_PRE_PASS`, roughness 0.05, slight tint, plus a fake interior (darker, with a cube-map) so cars do not look empty.
- Tyres: roughness 0.85, normal-mapped sidewall, a wet sheen when `wet` is set.

**b) Texture resolution**
- Most assets are 256–512 px. Expand `data/model-textures-hd.json` from 43 families to all hero and frequently seen assets (storefronts, lamps, benches, fleet). Keep the "same UVs only" rule from `model_texture_quality.gd`.
- Where higher-resolution sources do not exist, use **detail maps** instead of new atlases: `StandardMaterial3D.detail_enabled = true`, `detail_uv_layer = DETAIL_UV_2` with `uv2_triplanar = true`, `uv2_scale = 4`, and a tiling 512 px plaster/brick/metal micro-detail. Close-up surfaces look sharp and the original atlas stays the same. Add this to `visual_direction.prepare_facades()` as an Ultra option.
- Budget: the 8 GB M2 shares memory. Keep total VRAM textures ≤ 2.2 GB on Ultra and log `Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)` in the golden harness.

**c) Skin, foliage and cloth**
- Character skin: `subsurf_scatter_enabled = true`, `subsurf_scatter_strength = 0.35`, `subsurf_scatter_skin_mode = true`. Set `rendering/environment/subsurface_scattering/subsurface_scattering_quality = 1`.
- Leaves: `backlight_enabled`, `backlight = Color(.35,.45,.15)` for sunlight through leaves.

### 2.3 Water (G8)
The sea is visible from most of the map, so water quality matters a lot here.

**a) Make the sea opaque so SSR and probes reflect on it.** Godot does not apply SSR to alpha-blended surfaces. Remove `ALPHA` from `coastline_realism.gdshader` and fake transparency with refraction:
```glsl
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
// ...
vec2 refr_uv = SCREEN_UV + NORMAL.xz * 0.02 * (1.0 - absorption);
vec3 behind = textureLod(screen_tex, refr_uv, 0.0).rgb;
ALBEDO = vec3(0.0);                       // let emission carry the body colour
EMISSION = mix(behind, body, absorption) * (1.0 - fresnel) * mix(1.0, .5, night);
METALLIC = 0.0; ROUGHNESS = 0.03; SPECULAR = 0.5;   // fresnel reflection now comes from sky/probe/SSR
```
Keep `depth_draw_always` so SSR has depth. Check that swimming and the underwater view still read correctly (`marine.gd`).

**b) Displaced waves.** Replace the flat plane with a camera-following clipmap mesh: a 256² grid that snaps to 1 m around the camera, plus three outer rings at 2/4/8 m. Displace it in `vertex()` with 4–6 Gerstner waves whose amplitude scales with `storminess`. Also expose `wave_height(x, z, t)` in GDScript (same constants) so `marine.gd` boats and swimmers bob correctly. **Gate:** boats and the ferry must sample the same function, or hulls will clip.

**c) Foam and wakes.**
- Shoreline foam: reuse the current depth-based wash, plus a scrolling foam texture instead of pure procedural noise.
- Boat and ferry wakes: a 512² `SubViewport` "wake texture" centred on the camera. Each boat draws a soft additive stamp each frame. The water shader reads it as foam plus extra normal turbulence. Fade it by 2 %/frame. Update at 30 Hz.
- Caustics: a `Decal` projected downward over shallow sand and quay walls with an animated caustics flipbook, enabled only within 40 m of the camera in clear daylight.

**Acceptance:** the grazing-angle harbour shot reflects moored boats and the lighthouse. The ferry leaves a visible wake. ≤ +1 ms Ultra over today's water.

---

## 6. Phase 3: density and distance (G9, G10)

GTA 6 has far more objects per square metre. To add density on an M2, culling has to improve first.

### 3.1 Culling first
- Enable `rendering/occlusion_culling/use_occlusion_culling = true`. In the sector export, add an `OccluderInstance3D` per sector, baked from building shells only (not props). Buildings in Civic and Crestview block most of the view.
- Set `visibility_range_begin/end` + `visibility_range_fade_mode = FADE_SELF` on every prop class at import (benches 60 m, bollards 45 m, crates 50 m, lamps 250 m), stored in a table in `world_stream.gd`.
- **HLOD:** for each sector, bake one merged low-poly "proxy" mesh of all buildings (Blender script or Godot's `MeshInstance3D` merge tool), with an atlas. Show the proxy beyond 250 m with `visibility_parent` so individual buildings swap in close up. This allows `RADIUS` in `world_stream.gd` to grow from 2 → 3–4 sectors for a longer skyline without increasing draw calls.

### 3.2 Vegetation
- **Grass/ground cover:** a `MultiMeshInstance3D` per sector, generated from the terrain class map (`natural > 0.5` in the existing data). Use 3 card types (grass tuft, weeds, flowers) with alpha-scissor and a wind vertex shader. Density: 0 / 8 / 18 / 30 per m² within 25 / 40 / 60 m, faded by `visibility_range`.
- **Tree wind:** vertex shader on `scots-pine`/`olive-tree` foliage. Use vertex colour (or a UV height) as a bend mask, with sway amplitude from a global `wind_strength` uniform tied to weather (stronger in rain and storms).
- **Impostors:** beyond 120 m, replace trees with octahedral impostors (12-view atlas baked offline). This allows 10× more trees on hillsides at little cost.
- Add a **palm** model (Palm district). Tevy may have one in the catalogue; check before sourcing elsewhere.

### 3.3 Props and life
- Per-block prop scatter rules (bins, planters, bike racks, A-frames, café tables, newspaper boxes, parked scooters) in the same `scatter_decals.py` → extend it to `scatter_props.py`. Use `MultiMesh` for identical repeats.
- **Crowds:** keep skeletal walkers within 40 m. Beyond that, use `MultiMesh` crowds with **vertex animation textures** (bake a walk cycle to a texture offline; the vertex shader samples by `INSTANCE_CUSTOM.x` time offset), so 200+ distant pedestrians cost about one draw call. Swap between them where walkers turn corners or pass behind objects.
- Traffic density follows the fleet plan's performance gate (`TEVY-BAY-VEHICLE-PLAN.md` §5). This plan does not raise traffic counts on its own.
- Ambient motion: flags, awnings flapping (vertex shader), birds over the harbour (`GPUParticles3D` with a flap flipbook), steam vents, and moving clouds (Phase 4).

**Acceptance:** Civic Boulevard golden shot shows ≥ 2× today's visible props and ≥ 40 people without exceeding the Ultra budget. Draw calls measured with `Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME` must not rise more than 15 %.

---

## 7. Phase 4: sky, time of day, camera

### 4.1 Volumetric clouds and continuous time of day (G11)
- Change night from a toggle to a **continuous clock**. `world_weather.night_blend` already interpolates and `celestial()` already moves sun and moon. Add `time_of_day` (0–24 h) that drives `nb` and the sun angle on a 24-minute day. Keep `T` as "skip to next phase".
- **Clouds:** add a raymarched cloud layer to `tevy_coastal_sky.gdshader` using `render_mode use_half_res_pass` (Ultra) / `use_quarter_res_pass` (High), computing clouds only in `AT_HALF_RES_PASS` / `AT_QUARTER_RES_PASS` and compositing with `HALF_RES_COLOR` in the full pass:
  - A slab between 1,500 m and 3,500 m; 24 primary steps + 4 light steps; 3D Worley-Perlin noise (128³ `NoiseTexture3D`) + 32³ detail; Beer-Powder lighting with the existing `sun_vector`.
  - Animate with a `cloud_offset` uniform updated by GDScript at 10 Hz, not `TIME`. This keeps the shader's "re-render radiance only when a uniform changes" design. Set radiance to update at most every 2 s.
  - Keep the 2D clouds on Performance.
- Clouds should cast shadows: project the same coverage noise onto the ground as a slow-moving `light_projector` on the sun. Godot's directional lights do not support projectors, so use a large `Decal` with `modulate` darkening, or multiply into `terrain_finish` via a global shader uniform `cloud_shadow_uv`. The global uniform is cheaper and works on all ground.

### 4.2 Camera and post (G12)
Use Godot's `Compositor` / `CompositorEffect` (compute shaders, Forward+ only):
- **Motion blur** (Cinematic, optional on Ultra): `needs_motion_vectors = true`; sample `render_scene_buffers.get_velocity_texture()`. 8-tap tile-max per-object blur, clamped to 32 px, off on foot and on when speed > 40 km/h. File: `post/motion_blur.gd` + `post/motion_blur.glsl`.
- **DOF:** `CameraAttributesPractical.dof_blur_far_enabled` for photo mode and cutscenes only; a slight far blur in vehicles at speed on Cinematic.
- **Lens:** a sun lens flare sprite chain (screen-space, occlusion tested with a depth sample at the sun position), a subtle vignette, and 1–2 % film grain. Implement as one `CompositorEffect` pass with the LUT cross-fade from 1.1.
- **Camera feel:** a small FOV kick with speed, camera shake on cobbles and bumps, and handheld noise in photo mode. This is gameplay-camera work in the existing vehicle camera, not rendering.
- **Photo mode** (`P`): freeze, free camera, DOF/exposure/LUT/time-of-day sliders. GTA's marketing screenshots come from tuned cameras, and a photo mode lets players capture the same.

---

## 8. Phase 5: characters (G13), mostly art-bound

- Replace the astronaut player with a proper human character (CC0/CC-BY base, licence recorded). Minimum: 25–40k tris LOD0, 2K skin with SSS (2.2c), separate eye shader (cornea refraction + specular highlight), and hair cards with `alpha_antialiasing_mode = ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE` (requires MSAA) or alpha-hash + TAA/FSR2.
- Use the same human base mesh for ambient walkers, with 6–8 outfit and colour variants via a shader `INSTANCE_CUSTOM` tint.
- Retarget existing animations. Add foot IK (`SkeletonIK3D` or the 4.x `LookAtModifier3D` / IK modifiers) so feet plant on kerbs and slopes.
- This phase depends on assets more than on rendering. Start it in parallel with Phase 1.

---

## 9. Order of work, owners and gates

| Step | Item | Files touched | Effort | Gate |
| --- | --- | --- | --- | --- |
| 0.1 | Golden harness | `tests/native_graphics_live.gd` | 1 d | baseline PNGs committed |
| 0.2 | FSR2 / MetalFX | `native_settings.gd`, `native_graphics.gd` | 1 d | Ultra ≥ 60 fps @1080p with FSR2 Q |
| 0.3 | Cinematic preset | `native_graphics.gd`, `native_settings.gd` | 0.5 d | Settings saves/loads 0–3 |
| 1.1 | Exposure + LUT | `sunport.gd`, `world_weather.gd`, `assets/grade/` | 2 d | golden diffs reviewed |
| 1.2 | Wet world | `terrain_finish.gdshader`, `world_weather.gd`, `tools/bake_rain_fx.py` | 4 d | ≤ +1.5 ms Ultra |
| 1.3 | Night lights + windows | `street_lighting.gd`, `visual_direction.gd`, `tools/bake_window_masks.py` | 4 d | ≤ +1 ms Ultra |
| 1.4 | Decals + grime | `tools/scatter_decals.py`, `world_stream.gd`, `assets/decals/` | 4 d | ≤ +0.6 ms Ultra |
| 1.5 | Volumetric fog | `native_graphics.gd`, `world_weather.gd`, `visual_direction.gd` | 2 d | ≤ +1.2 ms Ultra |
| 2.1 | Probes + SDFGI | `world_stream.gd`, `data/probes/`, `project.godot` | 4 d | no probe-update hitch > 8 ms |
| 2.2 | Car paint + detail maps | `materials/car_paint.gdshader`, `fleet_pilot.gd`, `visual_direction.gd` | 3 d | texture mem ≤ 2.2 GB |
| 2.3 | Water rework | `coastline_realism.gdshader`, `marine.gd`, `tevy_ferry.gd` | 6 d | boats/swim/ferry tests pass |
| 3.x | Culling, HLOD, vegetation, crowds | `world_stream.gd`, tools, `ambient_people.gd` | 3–4 wk | draw calls +≤15 % |
| 4.x | Clouds, ToD, post, photo mode | `tevy_coastal_sky.gdshader`, `post/`, `world_weather.gd` | 2–3 wk | Cinematic ≥ 30 fps |
| 5.x | Characters | assets + `ambient_people.gd` | art-bound | alignment test passes |

**Release gate for every step:** same as the fleet plan. On the 8 GB M2 at 1920×1080: High and Ultra average ~60 fps, p99 ≤ 22 ms, no warm gap > 50 ms, no first-streaming stall > 100 ms. Run `tests/archipelago_smoke.gd --render-evidence --profile-sunport` and the rain-night variant, plus the existing live tests (`native_water_live.gd`, `civic_street_shadow_live.gd`, ferry/marine tests). Performance must not regress at all.

**Do first:** Phase 0 plus Steps 1.1–1.3 (about two weeks). Exposure, wet reflections and night lighting are where the build looks most unlike GTA 6, and none of them need new assets beyond small generated textures.

## 10. Risks

- **Metal cost of screen-space effects.** SSR was already turned off once for cost. Gate everything by preset and by weather state (SSR only when wet, volumetrics only near the camera), and measure every step.
- **8 GB of shared memory.** Higher-resolution textures, probes, SDFGI cascades and the shadow atlas compete with system RAM. Track texture memory in the harness and prefer detail maps to new atlases.
- **Water opacity change** affects swimming, the underwater view and the shoreline. It needs the full marine and ferry regression suite.
- **Shader compile stutter.** Every new material variant can hitch the first time it is seen. Godot 4.4+ has ubershader / pipeline pre-compilation. Confirm `rendering/shading/overrides/force_vertex_shading` stays off and warm new materials at load (spawn each off-screen once).
- **Licensing.** Decals, LUT source footage, characters and palms must follow the same credit manifest rules as the fleet plan. Do not use ripped GTA assets or imitate Rockstar branding. Use GTA 6 as a quality reference only.
