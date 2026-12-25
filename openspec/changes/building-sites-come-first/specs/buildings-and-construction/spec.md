## ADDED Requirements

### Requirement: A waiting site draws on the island's stores
A building site that waits for materials SHALL take what it still needs from the stores of its island in every tick, from the same stores, in the same order and without a road, as a new building does. Goods already on their way to the site SHALL count as delivered. A site that has all its materials SHALL start its building work in that tick.

#### Scenario: Bought planks finish a house
- **WHEN** a house waits with 0 of 4 planks on an island without a sawmill and the player buys 4 planks at the town center market
- **THEN** within 2 ticks the site has 4 of 4 planks and is being built

#### Scenario: A site takes part of what it needs
- **WHEN** a house waits with 0 of 4 planks and the stores hold 3
- **THEN** the site has 3 of 4 planks, the stores hold none, and the site still waits

#### Scenario: Nothing arrives twice
- **WHEN** a site needs 1 more plank, a carrier with 1 plank is on its way to it and the stores hold 10
- **THEN** the stores still hold 10 and the site gets the carrier's plank

#### Scenario: Another island's stores don't count
- **WHEN** a site on a colony waits for planks and only the home island holds some
- **THEN** the site still waits

#### Scenario: An old save's site goes on
- **WHEN** a save with a waiting house and 40 planks in the town center is loaded and runs 2 ticks
- **THEN** the house is being built and the town center holds 36 planks

### Requirement: Waiting sites come before workshops and houses
Waiting sites SHALL be served before any good leaves a store for a workshop, a house, an export or a home route in the same tick. Among several sites the one placed first SHALL be served first. The rule SHALL hold for every owner.

#### Scenario: A fire watch gets its wood before the sawmill
- **WHEN** a fire watch waits for 2 wood, a sawmill on the same road waits for wood, and 2 wood reach the town center
- **THEN** the fire watch gets both and the sawmill none of them

#### Scenario: Houses wait for a site
- **WHEN** a house site waits for 4 planks, citizens' houses need planks, and the player buys 4 planks
- **THEN** the site gets all 4

#### Scenario: The older site comes first
- **WHEN** two houses wait for 4 planks each and 4 planks arrive
- **THEN** the house placed first gets all 4
