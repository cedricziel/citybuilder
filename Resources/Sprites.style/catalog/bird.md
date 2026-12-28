---
source = "isokit"
---
## Function

The birds of the life layer: flocks of rooks crossing by day and dusk, and gulls wheeling over a coast in view. They only decorate.

## Visual identity

Rendered by IsoKit in the shared light rig, at the pixel density of the people. A rook is a dark grey-brown with a pale bill; a gull is warm white with pale grey wings, dark tips and an orange bill. `art.finalize` puts a faint light rim round each rook, so it stands out over dark forest and deep water. No baked shadow: the game lays `bird-shadow` on the ground far below. All eight screen headings are rendered and none is mirrored, since the light would flip with the sprite. Frames: wings up, the wide mid-beat (also the glide), down, recovery.

## Sprites

- `bird-rook-e-0`
- `bird-rook-e-1`
- `bird-rook-e-2`
- `bird-rook-e-3`
- `bird-rook-ne-0`
- `bird-rook-ne-1`
- `bird-rook-ne-2`
- `bird-rook-ne-3`
- `bird-rook-n-0`
- `bird-rook-n-1`
- `bird-rook-n-2`
- `bird-rook-n-3`
- `bird-rook-nw-0`
- `bird-rook-nw-1`
- `bird-rook-nw-2`
- `bird-rook-nw-3`
- `bird-rook-w-0`
- `bird-rook-w-1`
- `bird-rook-w-2`
- `bird-rook-w-3`
- `bird-rook-sw-0`
- `bird-rook-sw-1`
- `bird-rook-sw-2`
- `bird-rook-sw-3`
- `bird-rook-s-0`
- `bird-rook-s-1`
- `bird-rook-s-2`
- `bird-rook-s-3`
- `bird-rook-se-0`
- `bird-rook-se-1`
- `bird-rook-se-2`
- `bird-rook-se-3`
- `bird-gull-e-0`
- `bird-gull-e-1`
- `bird-gull-e-2`
- `bird-gull-e-3`
- `bird-gull-ne-0`
- `bird-gull-ne-1`
- `bird-gull-ne-2`
- `bird-gull-ne-3`
- `bird-gull-n-0`
- `bird-gull-n-1`
- `bird-gull-n-2`
- `bird-gull-n-3`
- `bird-gull-nw-0`
- `bird-gull-nw-1`
- `bird-gull-nw-2`
- `bird-gull-nw-3`
- `bird-gull-w-0`
- `bird-gull-w-1`
- `bird-gull-w-2`
- `bird-gull-w-3`
- `bird-gull-sw-0`
- `bird-gull-sw-1`
- `bird-gull-sw-2`
- `bird-gull-sw-3`
- `bird-gull-s-0`
- `bird-gull-s-1`
- `bird-gull-s-2`
- `bird-gull-s-3`
- `bird-gull-se-0`
- `bird-gull-se-1`
- `bird-gull-se-2`
- `bird-gull-se-3`

Packed in `Birds.atlas` with their shadow, so a sky full of birds draws from one texture.

## Recipe

- Operational frames: 4
- Moving part: wings
- Code: `Tools/IsoKit/Sources/IsoKitCore/Recipes/BirdRecipes.swift`
