# Tevy Bay: realism, city redesign, and gameplay plan

I’d **reshape the city block by block, not make the map bigger**. The goal is for you to know whether you’re in Civic, Sunport, or Pinecrest without looking at the minimap. I checked the current Godot world export: the same village house appears **44 times**, the same red cottage **43 times**, and one villa model **31 times** across the map. Not all of those placements are a problem. The ones to fix first are the repeats you can see together from the main roads. Repainting them won’t fix identical roofs, porches, and setbacks.

The native build already has the six landmasses, basic traffic and pedestrian routes, bridges, boating and swimming, and a tested drive-on ferry. The sky, water, wet surfaces, and streetlights are in. The last rainy-night Sunport–Civic drive averaged **60 FPS at 1080p on your M2**, but that was one route with ambient traffic disabled for repeatability. The next phase should improve what you see at street level without losing that frame pacing.

## 1. Survey the city and design one representative route

**Start with Civic → Sunport, plus one nearby residential side street.** It gives us a city junction, shopfronts, housing, an industrial transition, and the waterfront in one drive. Keep the main roads, ferry and delivery approaches, mission triggers, and useful shortcuts. Redesign the parcels and pedestrian spaces around them. Leave Central Park out of this pass while the separate session owns it.

- Map each visible parcel: building family, height, front door, sidewalk connection, slope, collision footprint, and gameplay dependency. Flag adjacent clones, blank walls facing streets, dead entrances, floating bases, and scenery that cuts into a lane or path.
- Draw a proposed block plan and three street elevations: Civic junction, residential hillside, Sunport quay approach. Pick the exact Tevy models after checking their dimensions, entrances, texture cost, and distant versions.
- Capture the same views before work: walking height, driver height, and one hillside or waterfront view. Use those cameras again for clear day and rainy night so the comparisons are fair.

## 2. Give each district a reason to look different

- **Civic / Downtown:** Keep the tallest buildings around the main junctions, step down onto side streets, and use continuous street-facing shopfronts. At the junction, put one identifiable corner building where you can see it coming. Use recessed entries or small forecourts to break long walls without blocking the sidewalk.
- **Hillside / Crestview:** Replace the worst clone rows first. Mix narrow townhouses, detached homes, and small walk-ups where the grades allow. Step foundations down the slope, vary setbacks and rooflines, and put stairs or a short ramp where the front door actually meets the street.
- **Sunport:** Keep warehouses, loading yards, and working berths where trucks and boats can reach them. Concentrate public frontage on the walk to Working Quay. Use one recognisable harbour building and a clear ferry approach instead of populating every open parcel with another shop or tank.
- **Pinecrest / North Coast:** Keep low buildings, steeper roofs, retaining stone, and a clear view of the hills. Let the garage and the village arrival be the landmarks, not a tall generic city block at the crest.
- **Islands:** Palm reads as a coastal village, Lighthouse as an exposed maritime settlement, Saltwick as a sparse former working town, and Basantapur as a heritage square. Don’t fill them all with the same suburb kit. Preserve Basantapur’s temple silhouettes and open courts.

**Housing rule:** Use a small district-specific kit of distinct silhouettes, then vary roofs, façades, porch or stair layouts, and lot depth. Don’t place the same silhouette on adjacent showcase lots unless it’s clearly an intentional terrace. Reuse materials, textures, and distant meshes so the player sees variety without the Mac loading a unique high-detail model for every house. Run a repeat check from road-level cameras, not just on the map.

## 3. Finish the realism where the player will notice it

1. **Ground contact and scale first.** Seat doors, stairs, foundations, trees, and parked vehicles on the final terrain. Make curbs and ramps agree with the visible mesh and collision. Walk the route and drive both directions before adding detail.
2. **Close-up materials next.** Give façades, roof edges, retaining walls, and dock hardware appropriate texture scale and roughness. Add wear where it makes sense: tire tracks and repairs on roads, runoff at curbs, weathering near the splash line. Use the existing Tevy materials and reserve high detail for places you can approach.
3. **Lighting and weather on top.** Use warm entrances and streetlamps against cooler ambient light. Keep crosswalks and steps readable without making midnight look like dusk. Add wet reflections selectively, improve rain at shelter edges and waves at the shoreline, then check snow on roofs, shoulders, and vehicle tops. Keep lights bounded; no blanket switch to expensive effects.
4. **Motion and sound last.** Improve wind variation, footsteps by surface, harbour ambience, and nearby traffic sound. Judge it while walking, driving, and crossing by boat, not just from stills.

**Before expanding:** The pilot must pass a normal walk and sedan drive in both directions; traffic must clear the junction; entrances, curbs, and cargo routes must still work. Review matched screenshots plus a short uninterrupted capture. On your M2 at 1080p, aim for a 60 FPS average, **p99 at or below 22 ms**, no warm hitch over 50 ms, and no cold-streaming pause over 100 ms in repeated runs. Test with traffic on as well as in the controlled comparison. Check an uphill route and a ferry arrival separately before calling the wider map smooth. These are targets, not results or a 4K promise.

## 4. Continue the game after the visual pilot passes

1. **Make the core loop dependable.** Finish walk/run/stop/turn animation and vehicle entry/exit; audit uphill traffic, pedestrian crossings, swimming exits, and the transition from ferry deck to land. Make GPS and the atlas agree with any changed walking or driving connection.
2. **Finish existing content before adding more.** Play through the full North Coast Run cargo endings in the native build with both the helicopter and boat. Verify payout, garage unlock, restart, and save/reload. Then finish Pinecrest Descent and After Dark, including the live timing and replay paths. The current tests cover pieces of these; they don’t establish full playthrough parity.
3. **Build a proper first session.** Verify a new player can go from the opening to their first job, first reward, and a reason to return to free roam. Then work through the remaining vehicle classes, jobs, progression, and UI against the web build. Add district-specific encounters only once existing routes and saves are reliable.
4. **Package and retest.** Validate clean launch, save compatibility in the native build, and a longer drive/boat session on the M2. Keep the original web project and deployment untouched.

**My first milestone:** redesign **one Civic junction, one hillside residential street, and the Working Quay approach**. That’s enough to tell whether the city looks designed rather than copied, without committing the whole map to the wrong style. No game files changed for this plan.
