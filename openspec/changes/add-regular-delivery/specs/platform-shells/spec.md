## ADDED Requirements

### Requirement: Switching the regular delivery
In an island game the market section of the home town center SHALL show, at the row of the luxury of the player's culture, a control that switches the regular delivery on and off, with the amount it brings each season and what that costs. While it is on and the last delivery was short, the section SHALL say why in one line: the stores had enough, the stores had no room, the treasury stays above its floor, or the market had no more this season. The control SHALL take focus on Apple TV and SHALL be disabled after the game is over. In every other game, and at every other town center, there SHALL be no such control.

#### Scenario: The control names amount and price
- **WHEN** the player of an island game in the Renaissance selects their home town center
- **THEN** the beer row offers the delivery with "up to 7 each season" and a price of $32 each

#### Scenario: A short delivery says why
- **WHEN** the last delivery brought 2 of 7 beer because of the treasury
- **THEN** the beer row says that the treasury stays above $500

#### Scenario: The row takes the focus on Apple TV
- **WHEN** the player moves down from the beer's buttons on Apple TV
- **THEN** the whole row of the delivery takes the focus, and pressing it switches the delivery

#### Scenario: No control outside island games
- **WHEN** the player of a single-island game selects their town center
- **THEN** the market section has no control for a delivery
