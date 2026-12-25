## MODIFIED Requirements

### Requirement: Fish jump near the coast

By day, every 8–15 s of scene time, one fish SHALL jump from a visible open-water tile (water on all eight sides) within 4 tiles of land, picked by a seeded generator from at most 200 random visible tiles. When none of them qualifies, that jump SHALL be skipped and the next one SHALL be due 8–15 s later. A jump SHALL make a short arc with a three-frame fish drawn in code, and a splash ring SHALL spread where it dives back in. Only one jump SHALL show at a time, at most 3 nodes. The fish SHALL be nodes of their own above the water and SHALL sort by the depth of the tile they jump from. No new jump SHALL start at night or while the game is paused, and a jump under way SHALL hold still. There SHALL be no fish with Reduce Motion on or below zoom 0.5.

#### Scenario: A fish jumps near the coast
- **WHEN** open water within 4 tiles of land fills a good part of the view, by day
- **THEN** within 15 s a fish jumps from an open-water tile within 4 tiles of land, in at most 3 nodes, and the next jump comes 8–15 s later

#### Scenario: Water is scarce
- **WHEN** a jump is due and none of the tiles tried is open water near land
- **THEN** no fish jumps, and the next jump is due 8–15 s later

#### Scenario: No fish
- **WHEN** it is night, the zoom is below 0.5, or Reduce Motion is on
- **THEN** no fish jumps

## ADDED Requirements

### Requirement: A status icon appears in its final place

A status icon SHALL appear at once, already standing on its building's roof line, and SHALL NOT move from there apart from its bob. The roof line SHALL come from data shipped with the sprites, as SHALL the flames', glow's and smoke column's place on a burning building.

#### Scenario: The first icon on a building look
- **WHEN** a building first needs a status icon
- **THEN** the icon appears over its roof in the same frame

### Requirement: Drawing reads no texture back

The game SHALL NOT read a texture's pixels back while it runs: doing so can crash the renderer. Roof lines, the ground's look strips and the HUD's icons SHALL come from data and images shipped with the game, which SHALL match the atlas sprites.

#### Scenario: The art changes
- **WHEN** a building sprite, ground tile or good icon in the atlas differs from the shipped roof line or image
- **THEN** the package's tests fail until the shipped data is rewritten
