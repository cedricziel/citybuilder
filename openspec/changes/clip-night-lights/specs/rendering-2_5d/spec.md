## ADDED Requirements

### Requirement: What stands in front covers the night lights

A night light (a lit window, the two panes, a hearth glow or a fire's glow) SHALL show only where no building, tree or rock drawn after its building covers it, pixel by pixel: it SHALL show through a gap, and a soft edge SHALL dim it by its alpha. What shows SHALL keep its brightness, colour and size. A light not yet worked out SHALL stay hidden.

#### Scenario: What stands in front covers the lit window behind it, as far as it reaches
- **WHEN** a building or tree stands in front of an inhabited house at midnight
- **THEN** its window shows only where they leave it open, and a house behind it changes nothing

#### Scenario: A light shows what it would if drawn in place
- **WHEN** a tall house, trees or a fire watch stand in front of a lit window or a fire's glow
- **THEN** the light shows as it would if drawn just above its own building

#### Scenario: A window half behind a cover keeps the other half as it was
- **WHEN** a cover hides half of a window
- **THEN** the other half is unchanged

#### Scenario: A light shows between the legs of a see-through tower
- **WHEN** a see-through tower stands in front of a light
- **THEN** the light shows between its legs

#### Scenario: A soft edge dims a soft glow by its alpha
- **WHEN** a half-transparent pixel lies over a glow
- **THEN** that part of the glow is dimmed by its alpha, and not cut off

#### Scenario: A light shows through the gap in a tree's crown
- **WHEN** a tree with a gap in its crown stands in front of a light
- **THEN** the light shows through the gap

#### Scenario: A hearth keeps flickering behind what covers part of it
- **WHEN** a building covers part of a working hearth at night
- **THEN** what shows of the glow keeps flickering

#### Scenario: A window shows whole again once what stood in front of it is gone
- **WHEN** the building in front of a lit window is demolished
- **THEN** the window shows whole

#### Scenario: A light waiting to be checked stays hidden
- **WHEN** dusk finds more lights than one frame checks
- **THEN** the others stay hidden until their frame

#### Scenario: A light waiting for its bake stays hidden
- **WHEN** a frame's bake time is used up
- **THEN** the lights still waiting stay hidden until baked

#### Scenario: By day every light shows its own art and no baked texture is kept
- **WHEN** day comes
- **THEN** every baked texture is let go

#### Scenario: A baked texture goes with its building
- **WHEN** a building with a baked light is demolished
- **THEN** its baked texture is let go

#### Scenario: Tiles that come and go far from every light clip nothing
- **WHEN** a pan at night brings terrain on screen away from every light
- **THEN** no light is checked again

#### Scenario: A tree arriving in front of one light clips that one
- **WHEN** a tree appears in front of one of two lit windows
- **THEN** that window is checked again and the other is not

#### Scenario: A hearth's glow is covered like a window
- **WHEN** a building in front covers a working bakery's hearth at night
- **THEN** the glow shows only where it is left open
