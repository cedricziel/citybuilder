## MODIFIED Requirements

### Requirement: Shipyard building kind
The buildings catalog SHALL include a `Shipyard` building kind with a default footprint of 2 tiles × 3 tiles. A shipyard SHALL satisfy the same shore-placement rule as a port (≥1 land tile, ≥1 water tile). While a ship is on order, a shipyard SHALL consume a configured recipe of input goods (default: 20 wood + 10 planks per ship) and, upon recipe completion, emit a new `Ship` entity at the water-side tile of its footprint.

#### Scenario: Shipyard requires inputs before producing
- **WHEN** a shipyard has only 10 wood in its input stockpile (recipe demands 20) and 10 planks
- **THEN** no ship entity is emitted and the shipyard does not consume the inputs

#### Scenario: Shipyard emits ship on recipe completion
- **WHEN** a shipyard accumulates 20 wood and 10 planks and completes its production duration
- **THEN** the recipe's inputs are consumed and a new `Ship` entity is added to the world at the shipyard's water-side tile, in `.idle` state with empty cargo

#### Scenario: Shipyard emits at most one ship per recipe cycle
- **WHEN** a shipyard completes a recipe at tick `T`
- **THEN** the next ship entity from this shipyard is emitted no earlier than tick `T + recipeDuration`

#### Scenario: Shipyard receives inputs via carriers
- **WHEN** a road-connected shipyard requires wood
- **THEN** the consumer pull behavior from `warehouses-and-logistics` causes a carrier to spawn from the nearest goods-buffer holding wood and deliver to the shipyard

## ADDED Requirements

### Requirement: Ships are built to order
A new shipyard SHALL have one ship on order. A launch SHALL end the order. An order command SHALL put one ship on order at the player's operational shipyard, and a cancel command SHALL end the order. Without an order a shipyard MUST NOT work, get goods from porters or have an issue. Cancelling SHALL leave the goods and the work done in the yard. A shipyard in a save from before this rule SHALL have one ship on order.

#### Scenario: The first ship needs no order
- **WHEN** a new shipyard is finished and gets its goods
- **THEN** it launches one ship without a command

#### Scenario: A shipyard stops after its ship
- **WHEN** a shipyard has launched its ship, and the stores hold 100 wood and 100 planks for the next 1,000 ticks
- **THEN** no further ship appears, no porter brings it goods, and it has no issue

#### Scenario: An order builds one more ship
- **WHEN** the player orders a ship at a shipyard that has launched one
- **THEN** porters bring the goods, one ship is launched, and the yard waits again

#### Scenario: A cancelled order costs nothing
- **WHEN** the player cancels with 20 wood and 10 planks in the yard and half of the work done, and orders again later
- **THEN** the goods stay in the yard meanwhile, and the ship is launched after the other half of the work

#### Scenario: An order in an old save
- **WHEN** a save without orders is loaded whose shipyard is halfway through a ship
- **THEN** that ship is launched, and no other one follows

#### Scenario: Only a shipyard of the player's takes orders
- **WHEN** an order names a sawmill, a rival's building or a shipyard still being built
- **THEN** the world doesn't change

### Requirement: A shipyard is supplied for one ship
Porters SHALL bring a shipyard with a ship on order no more of a good than one ship needs, counting what is in the yard and on its way.

#### Scenario: No wood for a second ship
- **WHEN** a ship is on order and the stores hold 100 wood and 100 planks
- **THEN** the yard never holds more than 20 wood and 10 planks, counting what is on its way
