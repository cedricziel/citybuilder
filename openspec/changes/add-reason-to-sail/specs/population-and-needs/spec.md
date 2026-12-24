## ADDED Requirements

### Requirement: A house moves up with its first luxury
In an island game a player's house that moves up to merchants SHALL take 1 unit of its culture's luxury from its hub into its own stock at that moment, and SHALL NOT move up when the hub holds none. Houses SHALL take it in ascending entity ID order, so a hub with 2 units lets at most 2 houses move up. A house that finds none SHALL move up as soon as the hub holds one and the house's other conditions still hold; its waiting time runs on meanwhile. Market porters still serve merchants first, so a unit is left for the next house only once the merchants' houses have theirs. Rivals' houses, and every game that is not an island game, SHALL keep "Houses advance and decline between tiers" as it stands.

#### Scenario: Two beers raise two houses
- **WHEN** five citizen houses of an island game are ready to move up in the same tick and their hub holds 2 beer
- **THEN** the two with the lowest IDs become merchants, each with 1 beer in stock, and the hub holds none

#### Scenario: The next beer raises the next house
- **WHEN** the three houses left behind are still ready, the two merchants' houses hold all the beer they can, and 1 beer reaches the hub
- **THEN** one of them becomes merchants on the next tick

#### Scenario: Other games let every ready house move up
- **WHEN** five citizen houses of a single-island game are ready to move up in the same tick and their hub holds 2 beer
- **THEN** all five become merchants
