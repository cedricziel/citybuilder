## Context

The night shade lies at z 95. A light must be above it to keep its brightness, which puts it above every building. SpriteKit has no depth test to take that back.

## Decisions

- **Clip each light's own sprite with a warp grid.** No texture is made or read back, the light keeps its atlas texture, and what shows is the same pixels as before. Masks (`SKCropNode`) cost a stencil pass each; a second texture per light costs memory and batching.
- **Ship the outlines as data.** Reading a texture back while the scene draws can crash the renderer (#652), and takes about 16 ms a texture. One byte per 1 pt column: the top of the sprite's solid pixels.
- **Only the top of a cover counts.** What stands in front stands lower on screen, so it covers from its top downwards.
- **Clip again only the lights a change can reach, and only in the dark.** The frames of the sprites that came or went, and of the buildings that gained a light, are kept; a light is clipped again when its lit box meets one. A pan re-clips a few lights near the screen edge, not all of them. By day nothing is kept and dusk clips everything once.

## Risks

- A light under a gap in a cover (between a tree's crown and the ground) is hidden too.
- Walkers, carriers and ships still pass under the lights: they move every frame.
