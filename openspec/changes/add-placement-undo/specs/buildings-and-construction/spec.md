# Spec Delta

## ADDED Requirements

### Requirement: Undoing the last placement

The player's placements after a `beginUndoStep` command SHALL form one step: one building, or one stretch of road. The latest step SHALL be offered for undo. `undoPlacement` for the offered step SHALL, at a tick boundary, remove what the step built, credit its full price and return each material to the store that gave it, past the store's limit if need be. An undone building MUST NOT count as having used materials in the season's statistics.

The offer SHALL end at the next placement or demolish, when anything of the step burns, when a good has moved in or out of it or is on its way, when a chapter goal is met, and after 300 ticks. Residents of a house SHALL NOT end it. An `undoPlacement` without a matching offer SHALL do nothing. Placements outside a step SHALL offer nothing.

#### Scenario: Undo takes a building back in full

- **WHEN** the player places a house in a step and undoes it
- **THEN** the money and the planks are as before and the tiles are free

#### Scenario: The offer says what an undo gives back

- **WHEN** a house is placed in a step
- **THEN** the offer names the house, its price and the planks each store gave

#### Scenario: Undo takes a whole road stretch

- **WHEN** three road tiles are placed in one step over three ticks and the step is undone
- **THEN** all three are gone and their price is back

#### Scenario: Materials go back to the stores that gave them

- **WHEN** two warehouses gave planks for a house, one filled up since, and the house is undone
- **THEN** each warehouse has its planks back

#### Scenario: A new placement moves the offer on

- **WHEN** a second house is placed in its own step and the first step is undone
- **THEN** nothing happens and the second house is offered

#### Scenario: Something built outside a step ends the offer

- **WHEN** a house is placed with no `beginUndoStep` after an earlier step
- **THEN** there is no offer

#### Scenario: A refused placement keeps the offer

- **WHEN** a placement on an occupied tile is refused
- **THEN** the earlier step is still offered

#### Scenario: A placement without a step offers nothing

- **WHEN** a building is placed with no `beginUndoStep`
- **THEN** there is no offer

#### Scenario: Demolishing ends the offer

- **WHEN** the player demolishes another building
- **THEN** there is no offer and undoing the step does nothing

#### Scenario: A fire ends the offer

- **WHEN** the placed house burns and the step is undone
- **THEN** the house stays and no money moves

#### Scenario: Goods moving in or out ends the offer

- **WHEN** a placed lumberjack hut finishes a production cycle
- **THEN** there is no offer

#### Scenario: A delivery on its way ends the offer

- **WHEN** a carrier is bound for the placed granary and the step is undone
- **THEN** the granary stays

#### Scenario: A house with residents can still be undone

- **WHEN** residents have moved into the placed house and the step is undone
- **THEN** the house and its residents are gone and the money and planks are back

#### Scenario: A house that has been supplied can not be undone

- **WHEN** a porter has delivered to the placed house and the step is undone
- **THEN** the house stays

#### Scenario: A met goal ends the offer

- **WHEN** a placed house completes a goal for houses and the step is undone
- **THEN** the house stays and the goal stays met

#### Scenario: The offer runs out

- **WHEN** 300 ticks have passed since the step
- **THEN** there is no offer

#### Scenario: An undone building used no materials

- **WHEN** a finished house is undone in the same season
- **THEN** the season's construction use of planks is 0

#### Scenario: The same commands undo the same way

- **WHEN** two equal worlds get the same placements and undo
- **THEN** they are equal
