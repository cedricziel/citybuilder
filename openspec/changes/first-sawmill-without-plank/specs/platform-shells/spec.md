## ADDED Requirements

### Requirement: A first sawmill's cost is shown as it is
Wherever the player sees what a sawmill costs or what its site waits for, the materials SHALL be those this sawmill would need or needs: 4 wood while the player owns no other sawmill, else 4 wood and 1 plank.

#### Scenario: The build tray before the first sawmill
- **WHEN** the island holds 4 wood and no plank and the player has no sawmill
- **THEN** the sawmill's tile does not say that a good is missing

#### Scenario: The placement bar of the first sawmill
- **WHEN** a first sawmill is pending
- **THEN** its materials read 4 wood and show no plank

#### Scenario: The placement bar of the second
- **WHEN** a sawmill is pending and the player has one
- **THEN** its materials read 4 wood and 1 plank

#### Scenario: A waiting first sawmill's card
- **WHEN** the player selects a first sawmill that waits for wood
- **THEN** its card has a line for wood and none for planks, and the planks page of the stocks does not list it
