## ADDED Requirements

### Requirement: The first family that loses the luxury is reported
In an island game, when a player's house of merchants falls back to citizens while the luxury was short for its whole grace, the simulation SHALL report it once per game, naming the house. It SHALL NOT report it while a ship sails a route that brings the luxury or its raw good home, or once a ship has brought one of them home. It SHALL report it also when the crop grows on none of the player's islands. That it was reported SHALL persist with the save. A save from before SHALL load as not reported. The rules for falling back SHALL stay as they are.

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

#### Scenario: A town without an island for hops is told too
- **WHEN** hops grow on none of the player's islands and a house of merchants falls back for want of beer
- **THEN** one event names that house

### Requirement: A house can say why it has no luxury
In an island game the simulation SHALL answer, for a player's house, why the culture's luxury is the only thing it lacks. A house of merchants lacks only the luxury when that is the only need it is short of; a full house of citizens when nothing else, a fever included, keeps it from moving up. It SHALL give no answer for any other house, nor while the house's market hub holds the luxury.

The answer SHALL name the season in which the market sells more, or that it still has some, by the same limit and the same season as the market's trades. It SHALL name one source: a ship brings too little, when a route brings the luxury or its raw good home, some has landed and the stores at home hold none of the raw good; a ship is still to bring it, when such a route has landed nothing yet or the stores at home hold raw good; the raw good waits on the island where it grows, with its amount, when a ship of the player's has no route; the island where it grows; or no island. The answer SHALL be worked out when it is asked for, and asking SHALL change nothing in the world.

#### Scenario: A house after the fall knows what is missing
- **WHEN** a house of merchants without beer falls back to citizens with the market sold out in spring
- **THEN** before and after the fall it answers that the market is sold out until summer and that hops grow on the colony
- **AND** the house is still full after the fall, with 6 citizens; a smaller one gives no answer until it is full again, because it also lacks residents

#### Scenario: Card and market turn with the season together
- **WHEN** a house lacks only beer, the market is sold out and the season changes
- **THEN** in the same tick the market sells beer again and the house answers that it has some

#### Scenario: A house that lacks more gives no answer
- **WHEN** a full house of citizens lacks beer and tools, and a house of merchants is short of beer and bread
- **THEN** neither gives an answer

#### Scenario: Waiting hops are counted
- **WHEN** 12 hops lie in the colony's port and the player's ship has no route
- **THEN** a house that lacks only beer answers that 12 hops wait on the colony

#### Scenario: A first trip is not too little
- **WHEN** a ship sails for hops and has landed none yet, and later has landed some that are used up
- **THEN** a house that lacks only beer first answers that a ship is still to bring it, and later that the ship brings too little

#### Scenario: No island grows the crop
- **WHEN** hops grow on none of the player's islands
- **THEN** a house that lacks only beer answers that no island grows it

### Requirement: The town knows what its merchants drink
The simulation SHALL give the units of the luxury the player's houses of merchants drink in one season when none runs short. Houses of rivals, of lower tiers and without residents SHALL NOT count.

#### Scenario: Full houses drink for a whole season
- **WHEN** the player has two houses of merchants with residents, an empty one and a house of citizens
- **THEN** the merchants drink 12 a season
