# Sunport → Civic free-roam polish

Work in order. Keep existing saves, landmarks, working routes, and the quiet HUD. Treat each row as a separate check-in: post scope before editing, then report the verified result with a matching capture where it helps. The pilot is not a map-wide certification.

| # | Task | Finish criteria | Status |
|---|---|---|---|
| 1 | Road, curb and frontage contact | Survey both traffic lanes and through sidewalk; repair verified grade/curb/entrance problems; drive and walk both ways. | Passed on surveyed flat corridor; hillside extension pending |
| 2 | Shoreline contact and access | Verify the quay ramp and a beach exit, block sheer seawalls except intended exits, inspect at swim height for exposed undersides. | Passed at Working Quay |
| 3 | Street identity and close-up materials | Distinguish Sunport and Civic frontage rhythms; vary repeated lots and ground transitions without moving protected routes. Daylight comparisons. | First Civic lot passed; remaining lots pending |
| 4 | Light, shadows and rain | Moving casters stay attached; nights remain readable; show the same site in day, dry night, and wet night. | Passed locally |
| 5 | First-session free roam and movement | Press Play and choose walking or driving without an obligatory task. Improve movement handoffs and surface cues while retaining optional activities and a quiet HUD. | Free roam and gait passed; surface audio pending |
| 6 | Traffic and pedestrians | Verify crossing yields, usable parked vehicles and no stuck service vehicle in the through lane. | Passed local pilot checks |
| 7 | Performance and evidence | Cold/warm route runs with traffic on, High/Ultra at actual 1920×1080. Target ~60 FPS, p99 ≤22 ms, no warm >50 ms or cold >100 ms; report misses, then record a continuous route. | Measured; smoothness gate still open |

Coordinate convention: native Godot X/Z, metres. Do not change the web project.

### Task 1 evidence
Four 399-point, half-metre collision scans found no missing surfaces on the level corridor. Three curb runs now have a 10.5 cm road-side lip with a shallow pavement transition and tapered ends; marked crossings are still flush. The sidewalk passed both directions at X 70.95, and the traffic-on sedan completed 180.2 m northbound and 179.3 m southbound. Use `tests/sunport_civic_contact.gd` and `tests/archipelago_smoke.gd -- --keep-traffic --city-traffic-qa`. No hilly route was certified in this step.

### Task 2 evidence
Working Quay’s dock edge blocked ordinary swimming. Pressing F at the marked ladder put the astronaut on the original dry deck; the connected ramp and a separate no-jump beach exit both passed under normal controls. Verified headless and in Forward+. Coverage is local, not a claim that every retaining wall or island shoreline has been checked.

### Task 3 evidence
One duplicated roadside shop at (82.203, −135) now uses a low brick corner-shop variant; its neighbor remains a noodle shop. The replacement uses the existing lot and has a measured visual setback to X 77.33. A horizontal wall ray and a walk past both lots passed. This is a first frontage, not the whole district.

### Task 4 evidence
A single nearby night spotlight may cast live shadows on High and Ultra; Performance and daylight leave it off. A fixed camera captures the shadow with the avatar on either side of the same lamp and shows wet pavement afterward. The FPS cost still needs the separate route gate.

### Task 5 evidence
Fresh saves start without a waypoint or delivery panel. Food Row offers the job in interaction range; opting in restores the original quay guidance and persistence. Walk visual speed follows measured ground speed instead of held input, so pressing against a wall no longer plays a full-speed stride. Walk 4.45 m/s, sprint 7.10 m/s, stop and stamina checks passed. Surface audio remains unchanged.

### Task 6 evidence
The marina courtesy stop distinguishes an approaching walker from a stationary or parallel-moving sidewalk pedestrian. A person in the crossing remains protected. Two-way yield/release checks, the harbour-court-to-pier walk, traffic-on drive, and blocked-door/clear-door/exit checks passed. A broader map-wide NPC signal audit remains outside this pilot.


### Task 7 evidence (MacBook Pro M2, Forward+)
Exact 1920×1080 game viewport, 100% 3D scale, 60 FPS target, rain/night, traffic on. “First” means first route after game startup, not a cleared OS cache. The second direction reuses resident sectors.

| Preset / pass | Average FPS | p99 | Worst |
|---|---:|---:|---:|
| High / first northbound | 59.95 | 19.18 ms | 32.97 ms |
| High / return southbound | 59.71 | 19.20 ms | **79.76 ms** |
| Ultra / first northbound | 57.76 | **29.00 ms** | 40.33 ms |
| Ultra / return southbound | 59.34 | 20.01 ms | 30.56 ms |

Both drives finished on both presets. No exact-1080p gap exceeded 100 ms. The 50 ms warm-gap and 22 ms p99 targets were missed. An earlier 2880×1620 Retina run also hit a 117.88 ms Ultra return gap; it is not part of the 1080p table. Replay via `--script tests/civic_pilot_performance.gd -- --qa-first-job --qa-north --qa-graphics --pilot-exact` (add `--pilot-high` for High). Movie Maker was a separate 720p run; the clip is not FPS evidence.

Next unresolved work: isolate the worst frames with route coordinates and renderer/streaming counters; verify the uphill connector with car and bike; continue audited frontage changes and add distinguishable surface audio. The current preview is not a full-map release or distribution build.

### Civic visual follow-through
The main Forward+ scene now keeps nearby streets out of distance haze in clear weather while retaining low visibility in fog. Matched shots use `tests/civic_visual_pilot_live.gd` with `--visual-pilot-original` for the old look. One fitted corner shop has a physical-looking awning, roof trim, projecting sills and a doorway threshold; no building collider moved. Six authored gutter pools fade with rain; the trial awning shelters the pavement directly beneath it. Two short tyre emitters activate only when a moving car's tyres enter a pool (85 physics ticks in the live check, off after leaving the pools); Performance disables the spray.

Ultra exact 1920×1080, rainy night, traffic on, same northbound drive in two comparison orders: before 58.29/58.04 FPS, p99 22.64/28.35 ms; after 57.78/57.85 FPS, p99 28.74/23.62 ms. No run exceeded 50 ms. The 22 ms p99 gate is still open, and these four first traversals do not establish a consistent p99 regression or a full-map result. Run `tests/civic_pilot_performance.gd -- --pilot-exact --visual-cost` and add `--visual-pilot-original` for its baseline.
