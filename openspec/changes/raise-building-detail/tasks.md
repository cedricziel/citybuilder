## 1. Light, soft edges and shared parts, switched off

- [x] 1.1 `Look` switch, default `classic`; `isokit --look`
- [x] 1.2 Accumulated light and soft plot edges
- [x] 1.3 Rich walls, roofs, openings, props, foliage
- [x] 1.4 Fix the study's faults: stones through the warehouse front, the shaft in hut roofs, bright vineyard hedges, smooth mine rocks
- [x] 1.5 Contact sheet of all recipes reviewed
- [x] 1.6 `make sprites-check-rich` checks every recipe; unit tests check a sample

## 2. Families

One PR per family: render it with `--look rich`, check it on game ground, fix its faults.

- [x] 2.1 Library and its variants: windows are flat black slabs, arched openings flat and dark
- [x] 2.2 Caravanserai, gallery and the Renaissance and Mediterranean house: flat dark arches; the gallery's sign is a blank white panel
- [x] 2.3 Modern houses and power plant: flat glass bands
- [x] 2.4 Domes (caravanserai, roastery, Middle Eastern house, library, town center, marketplace): smooth single colour
- [x] 2.5 Heaps (mine, smelter, steam engine) and the charcoal burner's turf mound: smooth
- [x] 2.6 Awnings and porch slabs of antiquity looks: flat orange; the weaver's cloths are flat rectangles, and its wheel frame draws over the cloth line in some renders (also today)
- [x] 2.7 Sacks (bakery, quern, windmill, toolsmith): plain white cylinders
- [x] 2.8 Ruins: posts near black, rubble as flat discs
- [x] 2.9 Windmill: smooth tower and cone roof
- [x] 2.10 Ships: blocky hulls
- [x] 2.11 Monument: plain white steps
- [x] 2.12 Temple garden: pond is a flat disc
- [x] 2.13 Walkers, carriers and animals: still blocky or smooth ovals; check walk cycles for crawling noise (design, Risks)
- [x] 2.14 Herb garden: flowers are smooth purple ovals

## 3. Dressing and variants

- [x] 3.1 Three looks per house, picked per building
- [x] 3.2 Dressing for the town center and the market

## 4. Switch on

- [x] 4.1 Content gate: grounding rule for soft plot edges (design D5), tests first
- [x] 4.2 Set `Look.shipped` to `rich`; render everything at `@1x` and `@2x`
- [x] 4.3 Keep IsoKit tests fast: `IsoKitCore` compiles optimised in debug builds; with `.rich` as the default the tests take about 40 s instead of 225 s, and about 3 s instead of 32 s today
- [x] 4.4 Check construction stages, moving parts and night lights in the game (construction and night lights passed in the running game, #862; moving parts checked on the rendered sprites only)
- [x] 4.5 Judge a town on spring, summer, autumn and winter ground, by day and night (spring, winter and night passed in the running game, #862; summer and autumn judged on composed towns only)
- [ ] 4.6 Update `design/web` sprites (`gen-sprites.mjs` takes `@2x`) and republish the design system

## 5. Close-up set

- [ ] 5.1 Render 4x idle art; choose a format (ASTC or PNG)
- [ ] 5.2 Load by zoom, off the main thread
- [ ] 5.3 Measure frame time and memory on a small iPhone; decide whether it ships
