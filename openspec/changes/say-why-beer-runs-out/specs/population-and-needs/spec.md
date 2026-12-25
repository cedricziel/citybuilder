## ADDED Requirements

### Requirement: The first family that loses the luxury is reported
In an island game, when a player's house of merchants falls back to citizens while the luxury was short for its whole grace, the simulation SHALL report it once per game, naming the house. It SHALL NOT report it while a ship sails a route that brings the luxury or its raw good home, once a ship has brought one of them home, or when the player owns no island where the crop grows. That it was reported SHALL persist with the save. A save from before SHALL load as not reported. The rules for falling back SHALL stay as they are.

#### Scenario: The first family that runs out of beer is reported
- **WHEN** a house of merchants in an island game has had no beer for its whole grace, and falls back to citizens
- **THEN** one event names that house

#### Scenario: A second family is not reported
- **WHEN** another house of merchants falls back for want of beer later, in this session or after a save and load
- **THEN** no event is reported

#### Scenario: Hunger is not a lack of beer
- **WHEN** a house of merchants with beer in store falls back because it has no bread
- **THEN** no event is reported, and a later house without beer still is

#### Scenario: Sailors need no word about beer
- **WHEN** a ship has brought hops home and a house of merchants falls back for want of beer
- **THEN** no event is reported

#### Scenario: A rival's family is not reported
- **WHEN** a rival's house of merchants falls back for want of beer
- **THEN** no event is reported

#### Scenario: Older island games can still be told
- **WHEN** an island game saved before this change is loaded and a house of merchants falls back for want of beer
- **THEN** one event names that house
