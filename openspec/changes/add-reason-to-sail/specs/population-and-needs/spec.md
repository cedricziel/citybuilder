## ADDED Requirements

### Requirement: A house moves up with its first luxury
In an island game a player's house that moves up to merchants SHALL have 1 unit of its culture's luxury of its own: the one it keeps already (see "Citizens keep one of their luxury"), or else one it takes from its hub at that moment. It SHALL NOT move up without one. Houses SHALL take it in ascending entity ID order, so a hub with 2 units lets at most 2 houses move up. A house that finds none SHALL move up as soon as the hub holds one and the house's other conditions still hold; its waiting time runs on meanwhile. Market porters still serve merchants first, so a unit is left for the next house only once the merchants' houses have theirs. Rivals' houses, and every game that is not an island game, SHALL keep "Houses advance and decline between tiers" as it stands.

#### Scenario: Two beers raise two houses
- **WHEN** five citizen houses of an island game are ready to move up in the same tick and their hub holds 2 beer
- **THEN** the two with the lowest IDs become merchants, each with 1 beer in stock, and the hub holds none

#### Scenario: The next beer raises the next house
- **WHEN** the three houses left behind are still ready, the two merchants' houses hold all the beer they can, and 1 beer reaches the hub
- **THEN** one of them becomes merchants on the next tick

#### Scenario: Other games let every ready house move up
- **WHEN** five citizen houses of a single-island game are ready to move up in the same tick and their hub holds 2 beer
- **THEN** all five become merchants

### Requirement: Citizens keep one of their luxury
In an island game a player's inhabited house of citizens that has none of its culture's luxury SHALL take 1 unit from its hub into its own stock, houses in ascending entity ID order, while the hub holds any. A hub SHALL give none while it serves a merchants' house, even one that has all the luxury it can hold, or a house of citizens that lacks nothing else to move up. The house SHALL take no second unit, and SHALL NOT use it up while it is a house of citizens.

A house that keeps its unit SHALL NOT count towards the luxury its hub holds back for its own houses, so another market of the player's can fetch it. The house SHALL count again as soon as it has none, or becomes merchants.

Rivals' houses, and every game that is not an island game, SHALL stay as they are.

#### Scenario: Each house of citizens keeps one beer
- **WHEN** three houses of citizens share a hub with 2 beer and no bread, tools or cloth, and 5 beer more arrive later
- **THEN** the two houses with the lowest IDs keep 1 beer each, then all three do, and after a season the hub still holds 4

#### Scenario: A ready house comes first
- **WHEN** a hub with 1 beer serves two houses of citizens with room for a resident and one that lacks nothing to move up
- **THEN** the beer stays in the hub until the ready house moves up with it

#### Scenario: A hub with merchants keeps its beer for them
- **WHEN** 1 beer reaches a hub that serves a house of citizens and a merchants' house
- **THEN** the house of citizens takes none

#### Scenario: Beer nobody needs goes to the next market
- **WHEN** a town center holds 4 beer, both houses of citizens it serves take one, and a marketplace on the same road serves a house of citizens without beer, no merchants' house and no house that is ready to move up
- **THEN** the marketplace fetches beer from the town center, and its house keeps one

#### Scenario: Other games leave the beer in store
- **WHEN** a single-island game has houses of citizens and 2 beer in their hub
- **THEN** the houses take none and pay their usual tax

### Requirement: A kept luxury pays and counts
While an inhabited house of citizens keeps a unit of the luxury, it SHALL pay $2 more tax per collection, and the unit SHALL count as the luxury it needs to move up.

#### Scenario: A house that keeps a beer pays more
- **WHEN** a full house of 6 citizens gets its beer
- **THEN** its tax rises from $12 to $14 per collection

#### Scenario: The beer it keeps takes the house up
- **WHEN** a house that keeps a beer finds bread, tools and cloth in its hub, and the hub holds no beer
- **THEN** it becomes merchants, and no other beer is used
