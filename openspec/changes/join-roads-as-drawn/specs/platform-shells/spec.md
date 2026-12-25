## ADDED Requirements

### Requirement: A road drag stays joined
While the player drags with the road tool, the session SHALL lay a tile only if it is the first of the stroke or shares an edge with the tile the stroke stands on: the last tile it laid, or the player's own road under the finger. Where the drag crosses a corner and the tile between is refused, the session SHALL lay the other tile of that corner if it may be built. The tiles of one drag SHALL stay one undo step.

#### Scenario: The drag goes around a farm's corner
- **WHEN** a road drag crosses from `(1, 2)` to `(2, 3)`, a farm stands on `(2, 2)` and `(1, 3)` is free grass
- **THEN** `(1, 2)`, `(1, 3)` and `(2, 3)` become road and share edges

#### Scenario: A drag that starts on a building
- **WHEN** a road drag starts on a sawmill and leads down over free grass
- **THEN** the first tile laid is the first free one, and all tiles laid share edges

#### Scenario: A demolish drag is unchanged
- **WHEN** the player drags the demolish tool over road, grass and road
- **THEN** both pieces of road are marked, as before

### Requirement: A stopped road drag says why
When neither tile of the next step may be built, the stroke SHALL stop and lay nothing until the finger is on a tile beside the one it stands on. The session SHALL show the reason once per stop, with the sound and haptic of a refused tap. Money the stroke has already spent SHALL count.

#### Scenario: The drag stops at a building
- **WHEN** a road drag reaches a building and both tiles of the next corner are occupied
- **THEN** no road is laid behind the building and the game shows "Tile occupied" once

#### Scenario: The drag goes on from the road
- **WHEN** a stopped stroke's finger comes back to a free tile that shares an edge with the last tile laid
- **THEN** that tile becomes road and the stroke goes on

#### Scenario: Money runs out during a drag
- **WHEN** the player drags a road over 4 free tiles with $10
- **THEN** the first 2 tiles are laid, the stroke stops, and the game shows "Not enough money"

#### Scenario: The drag ends on a tile it could go round
- **WHEN** a drag that could still go round a building is lifted on it
- **THEN** the game shows "Tile occupied"; a drag taken away shows nothing
