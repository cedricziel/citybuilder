## ADDED Requirements

### Requirement: Saves from before island games
A save without the island game flag SHALL load as a game that is not an island game, whatever its layout: every garden grows on every island, the market sells no luxury, houses move up as before, and no ship or goods are added. The save version SHALL NOT change for the flag. An island game SHALL still be one after it is saved and loaded.

#### Scenario: An old archipelago save keeps its rules
- **WHEN** an archipelago save from before this change, with a hop garden on a tropical island, is loaded and runs for 2,400 ticks
- **THEN** the garden has picked hops, the market sells no beer, and the player owns the ships it owned

#### Scenario: An island game stays one
- **WHEN** a new island game is saved and loaded
- **THEN** the loaded world equals the saved one, and a hop garden is still rejected on its home island
