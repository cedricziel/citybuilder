# difficulty-and-goals Specification

## Purpose
TBD - created by archiving change add-difficulty-and-goals. Update Purpose after archive.

## Requirements

### Requirement: Difficulty

A new game SHALL have a difficulty of Easy, Normal or Hard, defaulting to Normal. The difficulty SHALL set starting money ($1,500 / $1,000 / $700), starting stock (wood, planks, food: 10/8/4, 6/5/2, 4/4/1), upkeep (75% / 100% / 125%) and bankruptcy grace (150 / 50 / 50 ticks). Every difficulty's starting planks SHALL cover a house's material cost. No grace SHALL be shorter than the tax interval, and the game SHALL end only once the balance has been below zero for more ticks than the grace, so a balance that falls below zero on a collection tick always sees the next collection.

#### Scenario: Easy start

- **WHEN** a new game is created on Easy
- **THEN** it has $1,500 and the town center holds 10 wood, 8 planks and 4 food

#### Scenario: Every start affords a house

- **WHEN** a new game is created on Easy, Normal or Hard
- **THEN** the town center holds at least the 4 planks a house costs

#### Scenario: Hard upkeep

- **WHEN** upkeep of 4 is due on Hard
- **THEN** 5 is deducted

#### Scenario: Hard grace spans a tax interval

- **WHEN** the bankruptcy grace of each difficulty is compared with the tax interval
- **THEN** Easy, Normal and Hard give 150, 50 and 50 ticks, none shorter than the 50-tick interval

#### Scenario: A dip on a collection tick sees the next collection

- **WHEN** on Hard the balance falls below zero on a collection tick and the next collection, 50 ticks later, lifts it to zero or above
- **THEN** the game does not end

### Requirement: Difficulty shapes history events

History events SHALL fire with a 50% chance each year on Easy and Normal and 65% on Hard. Rats in the granary SHALL never be drawn on Easy and SHALL be twice as likely as each other event on Hard.

#### Scenario: Easy has no rats

- **WHEN** the events of years 1201 to 1400 are decided on Easy
- **THEN** none of them is rats in the granary

### Requirement: Goals

A scenario game SHALL track a list of goals — reach a population, reach an age, hold a stock of a good — and mark each goal met once its condition holds. When every goal is met the world SHALL be won and emit `scenarioWon` once. A sandbox game SHALL have no goals and never be won.

#### Scenario: Population goal

- **WHEN** a scenario with goal "40 residents" reaches 40 residents
- **THEN** that goal is met

#### Scenario: Winning

- **WHEN** the last unmet goal becomes met
- **THEN** the world is won and that tick's events include `scenarioWon`, and later ticks do not emit it again

### Requirement: Built-in scenarios

The game SHALL offer three scenarios: First Harvest (Antiquity, Easy: 40 residents and 20 bread in store), The Guild Town (Medieval, Normal: 30 merchant residents and 30 tools in store) and Steam and Smoke (Renaissance, Hard: reach the Industrial age).

#### Scenario: First Harvest setup

- **WHEN** a new game is created from First Harvest
- **THEN** it is in Antiquity on Easy with goals 40 residents and 20 bread

### Requirement: Difficulty shapes the decline grace

A house's decline grace SHALL be the tier's declared grace plus one on Easy, as declared on Normal, and one fewer on Hard, never below 1. A tier declared at 1 SHALL wait 1 interval on every difficulty.

#### Scenario: Easy waits one interval longer
- **WHEN** the decline grace of a tier declared at 3 is read on Easy, Normal and Hard
- **THEN** it is 4, 3 and 2

#### Scenario: A tier declared at one never waits longer
- **WHEN** the decline grace of a tier declared at 1 is read on Easy, Normal and Hard
- **THEN** it is 1, 1 and 1

#### Scenario: The grace never drops below one
- **WHEN** the decline grace of a tier declared at 2 is read on Hard
- **THEN** it is 1
