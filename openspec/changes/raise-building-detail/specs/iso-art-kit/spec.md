## ADDED Requirements

### Requirement: One switch chooses the look

IsoKit SHALL build every recipe in one of two looks, `classic` or `rich`, chosen by a single default, `Look.shipped`. `Look.shipped` SHALL stay `classic` until every building family has passed its review in the rich look. A command-line option MAY render the other look for review. The same recipes SHALL build both looks.

#### Scenario: The richer look ships switched off

- **WHEN** a recipe is built without naming a look
- **THEN** it has no part of the rich look, and its renders match the committed sprites within the regen tolerance

#### Scenario: The same recipes build richer parts

- **WHEN** the peasant house recipe is built in the rich look
- **THEN** its walls, roof and openings are built from the rich parts

### Requirement: The richer look keeps the kit's rules

In the rich look, every recipe SHALL pass the recipe rules at every stage and fit a cell fitted to that look. Window panes SHALL stay panes, so night lights light the same number of panes. Wall relief SHALL NOT stand proud of the block it covers.

#### Scenario: Every recipe passes the rules and fits its cell in the richer look

- **WHEN** every recipe is checked in the rich look
- **THEN** no rule or fit problem is reported

#### Scenario: Night lights keep their panes in the richer look

- **WHEN** a lit recipe is built in both looks
- **THEN** both builds have the same number of window panes

#### Scenario: Wall relief stays behind the wall face

- **WHEN** a stone, brick or plank block is built in the rich look
- **THEN** nothing of it lies beyond its two visible faces

#### Scenario: A door case stays within the classic one

- **WHEN** a door is built in the rich look
- **THEN** it reaches no higher than the classic door case

### Requirement: A released game shows one look

The atlas of a released game SHALL NOT mix sprites of the two looks. The change that sets `Look.shipped` to `rich` SHALL re-render every sprite IsoKit writes, including construction stages, operational frames, night lights and units, at `@1x` and `@2x`.

#### Scenario: The switch renders the whole set

- **WHEN** `make sprites-verify` runs after the switch
- **THEN** every IsoKit sprite matches a rich render

### Requirement: Soft plot edges count as grounded

A rich building's plot fades into the ground. Before the switch, the content gate's grounding rule SHALL accept it and SHALL still fail a building that floats. A building base sprite SHALL have a pixel of alpha 8 or more within 1 pt of the canvas bottom, and a pixel of alpha 128 or more within 4 pt of it. Otherwise the gate fails it with reason `not_grounded`.

#### Scenario: A faded plot passes

- **WHEN** the content gate inspects a rich building whose plot fades out toward the bottom vertex
- **THEN** it reports no `not_grounded` failure

#### Scenario: A floating building still fails

- **WHEN** the content gate inspects a building whose solid pixels end 10 pt above the canvas bottom, with or without a faint shadow under it
- **THEN** it reports `not_grounded`

### Requirement: Houses, the town center and the market vary

In the rich look, house looks SHALL carry plants and props, and SHOULD have three variants each, chosen per building. The town center and market SHALL carry dressing of their own.

#### Scenario: Neighbouring houses differ

- **WHEN** a town shows several houses of one tier
- **THEN** more than one variant appears

### Requirement: Close-up art is a separate set

4x art SHALL be a separate set that loads only while the camera is zoomed in, off the main thread, and SHALL ship only after frame time and memory are measured on a small iPhone. The `@2x` atlas SHALL remain what the game draws otherwise.

#### Scenario: Far out draws 2x

- **WHEN** the camera is at zoom 1 or farther out
- **THEN** no 4x texture is drawn
