# Basantapur landmarks

These assets are original geometry reconstructions exported from the local Nexperience project (not commercial game assets or scanned photographs). Models and surfaces are procedurally generated from Nexperience source; photo pixels and external texture files are not included. The colors of the Kal Bhairav relief are an artistic interpretation; architecture, relief and elevations are not professional surveys.

Footprint coordinates were sourced by Nexperience from [OpenStreetMap contributors](https://www.openstreetmap.org/copyright) (Open Database License). The detailed reconstruction bibliography in Nexperience is `references/basantapur-reconstruction-sources.md`.

The original projection is centered at 27.70455° N, 85.30735° E; +X points east, +Y up and +Z south. All positions are in metres and baked against that common datum. Use one shared transform in Downhill, not per-model recentering. The manifest describes original Nexperience collision shapes; Downhill preserves the Hanuman Dhoka gate opening. Kumari Ghar is exterior-only in gameplay; its courtyard is part of the visual model. Geometry is meshopt-compressed with WebP material textures at ≤512 px. The exports contain only the public Basantapur precinct: the landmark groups, nearby trees, and court and path surfaces in the manifest. They are not a copy of the Nexperience city.


## Tevy additions (CC0)
- [Frontier Boardwalk Section](https://tevy.dev/models/frontier-boardwalk-section) and [Stone Wall](https://tevy.dev/models/stone-wall), reused from Downhill’s shared selection.
- [Stacked Terracotta Pots](https://tevy.dev/models/stacked-terracotta-pots/v1/lod1.glb), only at the landing.
- [Red Brick normal, 1K](https://tevy.dev/materials/red-brick/v1/normal-1k.ktx2), used on Taleju’s brick without replacing the reconstruction’s color texture.

- [Granite Boulder](https://tevy.dev/models/granite-boulder), reused from Downhill and placed only along the shoreline.
- [Strangler Fig](https://tevy.dev/models/strangler-fig/v1/lod2.glb), original Tevy CC0 mesh placed at Nexperience's mapped tree points. Used as a visual stand-in, not a species survey.
- The fictional headland and lookout reuse Downhill's Tevy granite outcrops and park benches. The arrangement is original to Downhill and not reference geography for Kathmandu.
- Original Tevy CC0 v1 LOD2: pottery-stall, painted-terracotta-amphora, bracken-fern, oak-plank-bench, short-stone-lantern-on-rock, and storm-lantern. The originals are pinned and loaded as island-local instances.
- Jungle foliage and flowers use these original Tevy CC0 v1 meshes. [Bamboo Clump](https://tevy.dev/models/bamboo-clump), [Young Bamboo Clump](https://tevy.dev/models/young-bamboo-clump), [Hazel Shrub](https://tevy.dev/models/hazel-shrub), and [Tree Fern](https://tevy.dev/models/tree-fern) use LOD 2. [Split Leaf Monstera](https://tevy.dev/models/split-leaf-monstera), [Wildflower Patch](https://tevy.dev/models/wildflower-patch), [Heliconia Clump](https://tevy.dev/models/heliconia-clump), and [Broken Granite Boulder](https://tevy.dev/models/broken-granite-boulder) use LOD 1.
- Roaming wildlife uses the original animated Tevy CC0 v1 LOD 1 and 2 rigs. [Roe Deer](https://tevy.dev/models/roe-deer), [Red Fox](https://tevy.dev/models/red-fox), [Hooded Crow](https://tevy.dev/models/hooded-crow).

## Weathered precinct and terrace
- The lower landing walls reuse Tevy's original CC0 v1 [Stone Wall](https://tevy.dev/models/stone-wall) LOD 2. The fictional overlook ruins use Tevy CC0 v1 LOD 2 [broken wall](https://tevy.dev/models/jungle-temple-ruin-wall-broken), [standing column](https://tevy.dev/models/jungle-temple-ruin-column), [broken column](https://tevy.dev/models/jungle-temple-ruin-column-broken), [fallen column](https://tevy.dev/models/jungle-temple-ruin-column-fallen), and [rubble pile](https://tevy.dev/models/jungle-temple-ruin-rubble-pile).
- Tevy CC0 v1 LOD 2 [Hanging Vine Curtain](https://tevy.dev/models/hanging-vine-curtain), [Hanging Moss Drape](https://tevy.dev/models/hanging-moss-drape), and [Moss Tufts](https://tevy.dev/models/moss-tufts) dress low stonework and the pottery shelter.
- The landing treads, courtyard flags, and shelter structure are original Downhill geometry. Their finishes use Tevy [Paving Slabs](https://tevy.dev/materials/paving-slabs), [Clay Roof Tiles](https://tevy.dev/materials/clay-roof-tiles), and [Oak Floorboards](https://tevy.dev/materials/oak-floorboards) relief. The landmark finishes also use the existing [Red Brick](https://tevy.dev/materials/red-brick) normal and shared [Granite Rock](https://tevy.dev/materials/granite-rock) and [White Plaster](https://tevy.dev/materials/white-plaster) detail.
- `tevy-precinct-fig-distance.glb` simplifies the Tevy fig to 2,692 triangles for distance rendering. It reuses the original fig's materials and textures in-game.

- `heritage-skyline.glb` is a 44,666-triangle, untextured distance variant of the original Nexperience landmarks. It keeps the survey transforms and uses the landmark materials' approximate colors.

## Historic atmosphere pass

| Tevy CC0 model | SHA-256 of pinned v1 LOD2 GLB |
| --- | --- |
| [Clay Oil Lamp](https://tevy.dev/models/clay-oil-lamp/v1/lod2.glb) | `d3bd61d6d6880af5869e0d8a126e0a68f66b8a6767836497f7102dbf444e0c64` |
| [Ruin Platform](https://tevy.dev/models/jungle-temple-ruin-platform/v1/lod2.glb) | `1e3e84cc3775089db5ae582d555a68aed95343b09713a4716206f501006feef4` |
| [Ruin Steps](https://tevy.dev/models/jungle-temple-ruin-steps/v1/lod2.glb) | `cbfe7f0aa1b9b7b105413a67fea41a74c628b18b6a4dffda85682becbd923ea8` |

The Big Bell shelter is an original mesh based on the [municipal Tago Gan listing](https://kathmandu.gov.np/np/pages/qr) and a [photograph of the pillars and canopy](https://commons.wikimedia.org/wiki/File:Big_bell_of_Hanuman-Dhoka_Durbar_Square.jpg). It sits at an adapted courtyard location. The stone-spout court is an island interpretation inspired by [Maru Hiti](https://www.fid4sa.de/themen/selected-monuments/maru-hiti-kathmandu). The palace inscription stop interprets the Hanuman Dhoka entrance described in the [1975 site study](https://pahar.in/pahar/Books%20and%20Articles/Nepal/1975%20Introduction%20to%20Hanuman%20Dhoka%20by%20Stiller-s.pdf#page=25). The display carries no facsimile inscription. The art uses original geometry and Tevy materials. The lamp effects, pottery taps, and fountain ambience are synthesized in the game.
