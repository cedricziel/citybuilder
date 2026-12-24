# Spec Delta

## ADDED Requirements

### Requirement: Hold select undoes the last placement

While the map has focus, a tool is armed and a step is on offer for undo, a select held for 1 second SHALL take that step back, without moving focus. The offer is the one that stood when select went down, and it lasts ten seconds of play, as on the other platforms. Letting go after a hold of 0.4 seconds or more SHALL NOT place, paint, demolish or undo anything more.

A label above the tool strip SHALL name what was built and the money an undo gives back, say that holding select undoes it, and fill a ring while select is held. The label takes no focus. It SHALL show only while the offer stands and the hold would take it, and VoiceOver SHALL hear it once for each step. While the game stands still, the label SHALL say that the building goes on resume, with no hold.

A road painted from the select that starts painting to the select or Back that stops it SHALL be one step. While painting, holding select SHALL do nothing. Without an offer, holding select SHALL do nothing that it did not do before; in inspect mode it opens the tile menu as before.

#### Scenario: Holding select takes the last placement back

- **WHEN** select is held for 1 second after a lumberjack hut was placed, with the tool still armed
- **THEN** the hut is gone, the money is back and the tool stays armed

#### Scenario: Letting go after a hold places nothing

- **WHEN** select is released after a hold that undid a placement, with the reticle on a free tile
- **THEN** nothing is placed there

#### Scenario: A slow click neither places nor undoes

- **WHEN** select is released after 0.9 seconds
- **THEN** nothing is placed and nothing is taken back

#### Scenario: Without an offer holding select does nothing new

- **WHEN** select is held while placing, before anything was built
- **THEN** the placement stays pending and no tile menu opens

#### Scenario: An offer that ends under a held select stays

- **WHEN** the ten seconds run out while select is still down
- **THEN** the building stays

#### Scenario: Inspect keeps the tile menu hold

- **WHEN** select is held with the inspect tool while a step is on offer
- **THEN** the tile menu is requested and nothing is taken back

#### Scenario: A cancelled press undoes nothing

- **WHEN** the system cancels a select press
- **THEN** nothing is taken back

#### Scenario: The ring runs while select is held

- **WHEN** select goes down while the label shows
- **THEN** the ring runs until select is released

#### Scenario: The label lives as long as the offer

- **WHEN** focus moves to the HUD and back, and ten seconds of play pass
- **THEN** the label shows on the map only, and not after the ten seconds

#### Scenario: The undo label stays clear of the First steps card

- **WHEN** the label names the longest building or a long road while the card is open
- **THEN** the label does not reach the card, in any language

#### Scenario: A painted road stretch is one step

- **WHEN** three road tiles are painted and painting stops, and select is held
- **THEN** all three tiles are gone and their money is back

#### Scenario: Holding select while painting does nothing

- **WHEN** select is held while road painting is on
- **THEN** painting stays on and nothing is taken back

#### Scenario: VoiceOver hears the hold once

- **WHEN** painting stops and the game goes on
- **THEN** one announcement names the stretch and says that holding select undoes it
