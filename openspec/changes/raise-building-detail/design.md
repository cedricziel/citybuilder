## Context

`replace-generative-sprites-with-isokit` renders every sprite from recipes through one camera and one light rig (its D2 and D3). Recipes are parts plus numbers, so richer parts raise all 191 recipes without rewriting them.

That change stays in force. This one keeps its camera, anchors, atlas names, 256-colour PNGs (D8), `@2x` linear atlas (D7) and tolerance check (D5). It differs in two places, both only when the new look is on:

- its light rig (D3): many shadowed passes instead of one sun, one fill and screen-space occlusion
- its plot slab: a soft edge instead of a 12 cm overhang

It also reopens D7 for step 5. D7 rejected `@3x` because it would triple texture memory for a difference seen only at maximum zoom. The close-up set does not replace the `@2x` atlas: it loads only while the player is zoomed in, and ships only if the measurements allow it.

## Goals / Non-Goals

**Goals:** buildings that hold up at zoom 2; one set of recipes for both looks; a released game that shows one look.

**Non-Goals:** ground, road and shore art (needs its own canvas), sounds, image generation or third-party art.

## Decisions

### D1. One switch: `Look.shipped`

`Look` is `classic` or `rich`. Recipes and parts ask the builder which one it builds. `Look.shipped` is the only default, and it stays `classic` until step 4. `isokit --look rich` renders the new look for review without changing what ships.

A global mutable level, as in the prototype, was rejected: tests run in parallel, and a forgotten assignment would change shipped art.

### D2. Light by accumulation

`RichRenderer` renders each sprite as many passes with one shadowed light each and adds them on the GPU: 16 jittered camera positions, with 3 sun and 7 sky directions each. This gives soft shadows, sky occlusion and anti-aliasing without the classic rig's screen-space occlusion noise. It costs more render time. All 191 recipes and their states at 2x took 229 s on the development Mac.

### D3. Relief stays behind the wall face

Courses and boards end at the block's own face, over a core set back by their depth. Anything a recipe puts on a wall, such as a painted opening 2 cm deep, stays in front. A door case tops out where the classic one does, under the eaves.

### D4. Cells grow with the look

A richer overhang can need a cell 16 points wider or taller. Cells are fitted to the look being rendered. Anchors do not move.

### D5. Soft plot edges and the grounding rule

A rich plot thins out towards the bottom vertex. The old rule wanted a solid pixel (alpha 128 or more) within one pixel of the canvas bottom, and 114 of 122 buildings failed it per scale, measured on the step 1 renders. The renderer anchors on the canvas, not on the pixels, so nothing moves.

A building now fails `not_grounded` unless both hold:

- something visible (alpha 8 or more) reaches within 1 pt of the bottom row
- its solid pixels end no more than 4 pt above the bottom row

Measured on all 244 rich building pictures, cut to 256 colours: visible pixels end 0 px (1x) or at most 1 px (2x) above the bottom, and solid pixels at most 3 pt. All 244 fail when lifted by 2 pt. The second rule keeps a faint shadow from grounding a floating building.

A lower alpha alone was rejected for that reason.

### D6. The switch flips once

Step 4 renders every sprite in one PR, people, animals, ships and effects included, so that no light differs within a town.

Measured at the switch, both atlases compiled with `TextureAtlas`:

| | classic | rich |
|---|---|---|
| Sprite files | 2800 | 2848 |
| `Kit.atlas` in the repo (indexed PNG) | 16.1 MB | 21.9 MB |
| Compiled pages, as the app bundles them | 41.2 MB | 49.6 MB |
| `@2x` texture memory, every page loaded | 150 MB | 164 MB |

Memory on a device and frame rate are not measured.
### D7. Three looks per house (decided: option B)

A house look is one more sprite per house, so three looks multiply the atlas.

**Which look a building shows.** The scene picks `SpriteAtlas.variantIndex(coord:count:)` of the building's anchor tile, the hash that already picks grass variants, and asks for `<name>-v<n>`; a missing variant falls back to `<name>`. The anchor is already saved, so a house looks the same after loading and keeps its index when its tier rises. Nothing new is saved and `CityCore` does not change. A house rebuilt on the same tile gets the same look.

**Night lights** are shared. Variants add no pane and cover none (the three prototypes change no lit pixel), and `TextureFiltering.stem` already drops `-v<n>`. Chimney smoke looks up the same stem, so it needs no change either.

**Cost.** Measured on the rich renders, cut to 256 colours; memory is the trimmed `@2x` size.

| Option | New recipes | New files | App size | `@2x` texture memory |
|---|---|---|---|---|
| A. All 60 house looks | 120 | 240 | +5.7 MB | +48 MB |
| B. Base age only: 4 cultures × 3 tiers | 24 | 48 | +1.1 MB | +8 MB |
| C. Prop overlays per tier, drawn as a child sprite (estimate) | 0 | about 18 | under 0.5 MB | about 1 MB |

The atlas holds about 150 MB at `@2x` today (see the proposal). Frame rate and memory on a small iPhone are not measured.

C is the cheapest, but overlays must fit a strip free of every house's walls, so they cannot climb a wall or change shutters, and they need a second sprite per house in `CityRender2D`. Tinting the whole sprite was rejected: it recolours walls and roof alike.

**Decided: B.** Look 1 of each house carries dressing in all five ages at no extra cost; the other two looks, `<name>-v1` and `-v2`, exist for the base age. Later ages can follow one by one after step 5 measures memory, with no code change, because a missing variant falls back. `IsoWorldScene.shippedHouseLooks` stays 1 until the switch, so the classic set ships and asks for no variant.

### D8. Renders are slimmed in the atlas

The soft light leaves halos too faint to see and noise in every colour, and both cost space: unslimmed, the compiled pages grew by 21 MB and `@2x` texture memory by 34 MB. Slimmed they grow by 8 MB and 13 MB, of which the two further house looks are about 3 MB and 9 MB. `art.atlas` therefore draws alpha of 8 or less as nothing, so SpriteKit trims the halo, and rounds colour and soft alpha to steps of 4. The largest visible difference at game size is 9 of 255, in the halos. Drawn art (terrain, roads, icons) stays exact.

Rejected: 4096 px pages (10 MB less memory, 1 MB more app, coarser loading), RGB in steps of 8 (visible banding risk). Not decided: `TextureAtlas`'s compressed page format would shrink the pages much further without loss, but its load time is not measured.

## Risks / Trade-offs

- **[Winter reads as sand]** The winter ground averages RGB (220, 197, 168), as warm as summer grass (red exceeds blue by 52) and close to the beach's hue. `art.ground`'s snow albedo (0.84, 0.90, 0.98) is cool, but the sun (1.0, 0.80, 0.56) and sky light it turns cream. It is also flat (luma 190 to 209) and brighter than most of a building, so pale walls and roofs merge with it. A snowier look would change `art.ground`'s winter palette and light (bluer shade, more relief), the winter grass tiles and their transitions, `GroundTiles`, the winter forest and mountain objects, and the macro field's winter tint. It needs a design canvas first.

- **[Judged off the ground]** The sheets use flat green. Step 4 judges the set on all four season grounds in the game.
- **[Walking figures shimmer]** Surface noise is fixed in the world, so it can crawl across a moving figure's frames. Not yet checked; step 2 looks at walk cycles.
- **[Repository size]** Re-rendering 2,800 atlas files in one PR adds tens of megabytes to history (estimate).
- **[4x memory]** See the proposal. Step 5 measures before it ships anything.
