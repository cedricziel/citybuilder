## ADDED Requirements

### Requirement: Figures on the road walk along it

A carrier, porter or watchman SHALL reach its new tile along the road tiles between the two, also when several ticks passed between frames or it turned round, and SHALL sort by where each frame draws it.

#### Scenario: A figure that moved several tiles between frames walks the road
- **WHEN** a carrier is three tiles further on, round a corner, in the next frame
- **THEN** it walks along the road round the corner

#### Scenario: A step that arrives early keeps the corner
- **WHEN** the next step arrives before the glide to the corner has finished
- **THEN** the carrier still walks through the corner

#### Scenario: A figure that turned round between frames walks back along the road
- **WHEN** a figure reached the end of its road and set off back before the next frame
- **THEN** it walks the road to where it now is

#### Scenario: A figure's depth is that of where it is drawn
- **WHEN** a figure glides past a building
- **THEN** every frame sorts it by the place that frame draws it at
