## MODIFIED Requirements

### Requirement: Manifest actions
A `ManifestAction` SHALL be exactly one of two cases: `.loadUpTo(good: Good, qty: Int)` or `.unloadUpTo(good: Good, qty: Int)`. Ships executing a manifest at a port MUST apply actions in declared order, each action MUST be capped by the ship's free capacity (for loads) or current cargo of that good (for unloads), and each action MUST further be capped by what the port's goods buffer can provide or, for that good, accept.

A load SHALL fill the ship up to the amount the route wants on board, not add its quantity to what is there. That amount is the sum of the route's loads of the good since its last unload of it, up to and including this one, in the order the ship runs them; a route that never unloads the good counts from its first stop. The ship loads only that amount minus what it carries. When nothing is missing, the action is done at once. An unload of a good the ship has none of is done at once too: at any port, a ship waits to unload only while the port can't take what it carries. Home routes keep their own rule.

#### Scenario: Load action up to ship capacity
- **WHEN** a ship with 20 units of free capacity executes `.loadUpTo(wood, 50)` at a port holding 70 wood
- **THEN** the ship's wood cargo increases by 20 and the port's wood stock decreases by 20

#### Scenario: Load action up to port stock
- **WHEN** a ship with 60 units of free capacity executes `.loadUpTo(wood, 50)` at a port holding 30 wood
- **THEN** the ship's wood cargo increases by 30 and the port's wood stock decreases by 30

#### Scenario: Unload action up to port free capacity
- **WHEN** a ship carrying 40 wood executes `.unloadUpTo(wood, 50)` at a port with room for 25 more wood
- **THEN** the ship's wood cargo decreases by 25 and the port's wood stock increases by 25

#### Scenario: Manifest actions execute in declared order
- **WHEN** a ship carrying 100 planks docks at a port holding 70 wood whose manifest is `[.unloadUpTo(planks, 50), .loadUpTo(wood, 50)]`
- **THEN** the unload runs first, freeing ship capacity, and the load proceeds against the freed capacity in the same docking turn

#### Scenario: A load buys only what was unloaded
- **WHEN** a route buys 20 wood at one port and unloads 20 at home, home has room for 5, and the ship docks at home and then at the buying port again
- **THEN** the ship carries 15 wood after home and 20 after the buying port

#### Scenario: Two buying stops carry both loads
- **WHEN** a route loads 20 wood at each of two ports and never unloads it
- **THEN** the ship carries 20 wood after the first stop and 40 after the second, and the next lap loads nothing

#### Scenario: A load at the player's port fills up to the amount
- **WHEN** a ship carrying 15 wood runs `.loadUpTo(wood, 20)` at a port holding 30 wood, on a route that unloads wood at another stop
- **THEN** it loads 5 wood and the port keeps 25

#### Scenario: An unload of nothing is done at once
- **WHEN** a ship with no planks on board docks, at the player's port or a rival's, with `[.unloadUpTo(planks, 20), .loadUpTo(food, 20)]`
- **THEN** it loads the food in the same docking turn

#### Scenario: A full port still holds an unload
- **WHEN** a ship carrying 20 planks docks at a port with no room for planks
- **THEN** it waits under the dock timeout
