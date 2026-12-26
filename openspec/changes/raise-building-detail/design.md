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

## Risks / Trade-offs

- **[Judged off the ground]** The sheets use flat green. Step 4 judges the set on all four season grounds in the game.
- **[Walking figures shimmer]** Surface noise is fixed in the world, so it can crawl across a moving figure's frames. Not yet checked; step 2 looks at walk cycles.
- **[Repository size]** Re-rendering 2,800 atlas files in one PR adds tens of megabytes to history (estimate).
- **[4x memory]** See the proposal. Step 5 measures before it ships anything.
