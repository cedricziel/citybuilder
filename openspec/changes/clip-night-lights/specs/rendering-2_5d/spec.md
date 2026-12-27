## ADDED Requirements

### Requirement: What stands in front covers the night lights

A night light (a lit window, the two panes, a hearth glow or a fire's glow) SHALL show only where no building, tree or rock drawn after its building covers it. What shows SHALL keep its brightness, colour and size.

#### Scenario: What stands in front covers the lit window behind it, as far as it reaches
- **WHEN** a building or tree stands in front of an inhabited house at midnight
- **THEN** its window shows only above what stands in front, and a house behind it changes nothing

#### Scenario: A window shows whole again once what stood in front of it is gone
- **WHEN** the building in front of a lit window is demolished
- **THEN** the window shows whole

#### Scenario: Tiles that come and go far from every light clip nothing
- **WHEN** a pan at night brings terrain on screen away from every light
- **THEN** no light is clipped again

#### Scenario: A tree arriving in front of one light clips that one
- **WHEN** a tree appears in front of one of two lit windows
- **THEN** that window is clipped again and the other is not

#### Scenario: A hearth's glow is clipped like a window
- **WHEN** a building in front covers a working bakery's hearth at night
- **THEN** the glow shows only above it
