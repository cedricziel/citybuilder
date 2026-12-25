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

A status icon SHALL appear only once its building's roof line is known, already standing on it, and SHALL NOT move from there apart from its bob. Measuring the roof line SHALL NOT hold up a frame.

#### Scenario: The first icon on a building look
- **WHEN** a building whose look has not been measured needs a status icon
- **THEN** no icon shows until the roof line is measured, and then it appears over the roof

### Requirement: A fire lights once its roof line is known

A burning building SHALL be darkened by soot from its first frame. Its flames, glow and smoke column SHALL appear only once its roof line is known, already at the roof, also while the game is paused. Measuring the roof line SHALL NOT hold up a frame.

#### Scenario: The first fire on a building look
- **WHEN** a building whose look has not been measured catches fire
- **THEN** it is sooty at once, and flames, glow and smoke appear at its roof when the roof line is measured
