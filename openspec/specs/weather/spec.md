# weather Specification

## Purpose

Now and then a season brings snow, rain or fog at the coast. Weather is looks only: nothing in the simulation reads it and no save holds it.

## Requirements

### Requirement: The season decides the weather

A season SHALL have at most one spell, and about every second season other than summer SHALL have one. Winter SHALL bring snow. Spring and autumn SHALL bring rain or coast fog. Summer SHALL bring none. A spell SHALL last 25 to 40 real seconds, unless a hazard or the end of its season cuts it short, as happens more often at 3×. Whether a season has a spell, and which, SHALL follow from the world's seed and the season alone.

#### Scenario: Snow falls only in winter

- **WHEN** the schedule is read for many seasons
- **THEN** every winter spell is snow and no other season has snow

#### Scenario: Spring and autumn bring rain or coast fog

- **WHEN** the schedule is read for many springs and autumns
- **THEN** their spells are rain or coast fog

#### Scenario: Summer has no weather

- **WHEN** the schedule is read for any summer
- **THEN** there is no spell

#### Scenario: About every second season that can has a spell

- **WHEN** the schedule is read for many seasons other than summer
- **THEN** about half of them have a spell

#### Scenario: A spell lasts 25 to 40 seconds

- **WHEN** a season has a spell
- **THEN** it lasts at least 25 and at most 40 seconds

#### Scenario: The same seed and date give the same weather

- **WHEN** the schedule is read twice with one seed, and once with another
- **THEN** the first two agree and the third differs

#### Scenario: Coast fog rises in the morning

- **WHEN** a season's spell is coast fog
- **THEN** it starts between dawn and mid-morning, at least 50 ticks into its season

#### Scenario: A season has at most one spell

- **WHEN** a season's spell has ended
- **THEN** no other spell starts in that season

#### Scenario: The snapshot carries the seed

- **WHEN** a snapshot is taken of a world
- **THEN** it carries the world's seed

### Requirement: Weather keeps clear of alarms

No spell SHALL start while a building burns, or while a blight or a fever is warned or under way. A spell under way SHALL clear within 2 seconds of one of these, even when it has passed sooner.

#### Scenario: No spell starts during a fire, blight or fever

- **WHEN** a spell is due while a building burns
- **THEN** it does not start

#### Scenario: A hazard clears the weather within 2 seconds

- **WHEN** a fire breaks out during a spell
- **THEN** the weather fades and is gone 2 seconds later

#### Scenario: A hazard's ending runs to its end

- **WHEN** a hazard passes while the weather is fading
- **THEN** the weather still ends

### Requirement: Weather keeps to its season

When the season changes to one that cannot bring the spell under way, the spell SHALL fade out over 4 seconds. A forced spell is exempt.

#### Scenario: A season that cannot bring it ends the spell

- **WHEN** winter turns to spring while it snows, or spring or autumn ends while it rains or fog lies
- **THEN** the weather is gone 4 seconds later

#### Scenario: A forced spell outlasts its season

- **WHEN** snow is forced as winter ends
- **THEN** it goes on snowing

### Requirement: A spell runs in real time

A spell SHALL change the light first, then let rain or snow fall, and at its end thin the fall before the light returns. Wet roads SHALL dry after the rain. The spell SHALL run in real seconds: it holds while the game is paused, runs no faster at 2× or 3×, and advances at most a tenth of a second in one frame. A jump of the clock, such as a loaded save, SHALL clear the weather.

#### Scenario: The light changes before anything falls, and returns after

- **WHEN** a spell starts and ends
- **THEN** the light changes before the fall begins and returns after it has stopped

#### Scenario: Wet roads dry after the rain

- **WHEN** a rain spell ends
- **THEN** the roads are still wet for a while and then dry

#### Scenario: A paused game holds the weather

- **WHEN** the game is paused during a spell
- **THEN** the weather stays as it is

#### Scenario: Game speed does not hasten a spell

- **WHEN** the same real time passes at 1×, 2× and 3×
- **THEN** the spell is equally far along

#### Scenario: A return from the background does not jump

- **WHEN** a frame reports an hour since the last one
- **THEN** the spell advances by a tenth of a second

#### Scenario: A jump of the clock clears the weather

- **WHEN** the tick count jumps during a spell
- **THEN** the weather is gone at once

### Requirement: A debug launch can force a spell

A Debug build SHALL be able to force one kind of weather: it starts at once, in any season, and starts again when it ends.

#### Scenario: A forced spell starts at once and repeats

- **WHEN** rain is forced in summer
- **THEN** it rains at once, and again after the spell ends
