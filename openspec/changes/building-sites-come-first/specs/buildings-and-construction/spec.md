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
Waiting sites SHALL be served before any good leaves a store for a workshop, a house, an export or a home route in the same tick. The rule SHALL hold for every owner.

#### Scenario: A fire watch gets its wood before the sawmill
- **WHEN** a fire watch waits for 2 wood, a sawmill on the same road waits for wood, and 2 wood reach the town center
- **THEN** the fire watch gets both and the sawmill none of them

#### Scenario: Houses wait for a site
- **WHEN** a house site waits for 4 planks, citizens' houses need planks, and the player buys 4 planks
- **THEN** the site gets all 4

### Requirement: The oldest waiting site is served completely first
When several sites of an owner wait on an island, the one placed first SHALL get all it needs of a good, counting what is on its way to it, before a younger site gets any of that good. This SHALL hold for goods from the stores and for a producer's carriers, which SHALL serve the oldest such site their road reaches, not the closest. A good the older site no longer needs SHALL go to the next site.

#### Scenario: Two sites are not both left half supplied
- **WHEN** two houses wait for 4 planks each and 6 planks reach the town center 2 at a time
- **THEN** the house placed first has 4 of 4 planks and is being built before the second gets any, and the second then has 2 of 4

#### Scenario: A sawmill serves the older site, not the closer one
- **WHEN** a sawmill's road reaches two houses that wait for 4 planks each, and the one placed second is closer
- **THEN** its first 4 planks go to the house placed first and the next 4 to the second

#### Scenario: Another good does not hold up the younger site
- **WHEN** the older site has all its planks and waits for wood only, and a younger site waits for planks
- **THEN** the next planks go to the younger site
