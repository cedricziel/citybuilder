## Context

The night shade lies at z 95. A light must be above it to keep its brightness, which puts it above every building. SpriteKit has no depth test to take that back.

## Decisions

- **Bake each covered light on the CPU.** Its pixels are multiplied by what the alpha of the sprites in front leaves of them, and shown as an ordinary texture. Uncovered lights keep their atlas texture, wholly covered ones are hidden. Only the lit part of a light is kept, a few kilobytes.
- **Not a warp grid.** It was built and tried first: SpriteKit on iOS does not follow an uneven grid as macOS does, and a per-column outline cannot hold the gap under a structure.
- **Ship the masks and the lights art as data.** Reading a texture back while the scene draws can crash the renderer (#652).
- **Spread the work.** Each frame checks at most 64 lights and bakes for about 2 ms. A light waiting its turn is hidden, so nothing flashes on a roof. Only dusk has that many.
- **Check again only what a change can reach, and only in the dark.** The frames of the sprites that came or went, and of the buildings that gained a light, are kept. A light whose covers are the same as before keeps its bake. By day every baked texture and decoded sprite is let go.

## Risks

- A baked light is a texture of its own, so it batches with nothing: a few more draw calls, more the more of the town is on screen.
- A swaying tree covers as it stands upright.
- Walkers, carriers and ships still pass under the lights: they move every frame.
