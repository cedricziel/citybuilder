# population-and-needs Specification

## Purpose
TBD - created by archiving change add-mvp-foundation. Update Purpose after archive.

## Requirements

### Requirement: Houses host population
A house building SHALL be capable of hosting a bounded number of population units. Population MUST grow into a house over time when needs are satisfied and decline when needs stay unmet beyond the tier's grace (see "Houses decline only after a grace period").

#### Scenario: House grows when needs met
- **WHEN** a house is operational, road-connected, and all its needs are continuously satisfied for the configured growth interval
- **THEN** its population count increases by one up to its capacity

#### Scenario: House shrinks when needs unmet
- **WHEN** a house has had an unmet need for its grace of consumption intervals and then continuously for the configured decline interval
- **THEN** its population count decreases by one, not below zero

### Requirement: Per-pop needs in MVP
Each population unit SHALL declare needs from a fixed MVP set: at minimum `housing` (implicit, satisfied by living in a house) and `food`. Houses MUST also require `planks` for upkeep, consumed at a configured rate.

#### Scenario: Food need satisfied by stocked warehouse
- **WHEN** a road-connected warehouse within service range holds food in stock
- **THEN** the house's food need is reported as satisfied

#### Scenario: Plank upkeep consumed over time
- **WHEN** a house has population and the upkeep interval elapses
- **THEN** one plank is consumed from a connected warehouse (or upkeep is reported unmet if none available)

### Requirement: Satisfaction tracking
Each house SHALL expose a per-need satisfaction state (`satisfied` / `unmet`) and an aggregate happiness or satisfaction summary readable by UI and economy systems.

#### Scenario: UI reads satisfaction per house
- **WHEN** the player inspects a house
- **THEN** the inspector shows each need with its current satisfaction state

### Requirement: Tax generation
Operational houses with population SHALL generate tax income each configured interval, contributing to the player's money balance. The tax rate per population unit MUST depend on the house's tier (see "Taxes scale with tier").

#### Scenario: Populated house produces tax
- **WHEN** a peasant house with population P operates for one tax interval
- **THEN** the money balance increases by P × the peasant tax rate

#### Scenario: Empty house produces no tax
- **WHEN** a house has zero population
- **THEN** no tax is added to the money balance for that house

### Requirement: Population aggregate
The simulation SHALL expose a total population count across all houses, queryable by the HUD without iterating individual entities at render time.

#### Scenario: HUD reads total population
- **WHEN** the HUD displays the population indicator
- **THEN** the value equals the sum of all house population counts as of the most recent tick snapshot

### Requirement: Town center supplies house needs

A road-connected town center SHALL count as a source for house needs in the same way as a road-connected warehouse. A house's food or plank need MUST be reported as satisfied only when a goods buffer holding that good shares a road network with the house: a road path MUST connect a road tile next to the house to a road tile next to the buffer.

#### Scenario: Town center food satisfies a connected house

- **WHEN** a house and the town center are both road-connected and the town center holds food
- **THEN** the house reports its food need as satisfied

#### Scenario: Unconnected town center does not satisfy needs

- **WHEN** the town center holds food but has no adjacent road
- **THEN** a road-connected house with no other food source reports its food need as unmet

#### Scenario: Separate road networks do not share goods

- **WHEN** a house touches one road and the town center, holding food, touches a different road that is not connected to the first
- **THEN** the house reports its food need as unmet

### Requirement: Houses consume food and planks

Every 100 ticks, each operational house with population SHALL consume, from goods buffers on its road network, 1 food per 2 residents (rounded up). Citizen and merchant houses MUST also consume 1 plank, and merchant houses MUST consume 1 bread per 4 residents (rounded up). Buffers are drained in ascending entity-ID order. When the buffers cannot cover the full amount of a good, the house MUST consume what is available and report that need as unmet until the next consumption succeeds.

#### Scenario: Populated house eats food on the consumption interval

- **WHEN** a citizen house with 4 residents shares a road network with a town center holding 10 food and 10 planks, and the consumption interval elapses
- **THEN** the town center holds 8 food and 9 planks

#### Scenario: Peasants consume no planks

- **WHEN** the consumption interval elapses for a peasant house with 4 residents next to a town center holding 10 food and 10 planks
- **THEN** the town center holds 8 food and 10 planks

#### Scenario: Merchants eat bread

- **WHEN** the consumption interval elapses for a merchant house with 8 residents next to a town center holding 10 food, 10 planks and 10 bread
- **THEN** the town center holds 6 food, 9 planks and 8 bread

#### Scenario: Unmet consumption reports the need as unmet

- **WHEN** the consumption interval elapses for a populated house whose only connected buffer holds no food
- **THEN** the house reports its food need as unmet

#### Scenario: Empty house consumes nothing

- **WHEN** the consumption interval elapses for a house with zero residents
- **THEN** no food or planks leave the connected buffers

### Requirement: Houses have a population tier

Each house SHALL belong to one of three tiers: peasants (1), citizens (2) and merchants (3). A newly built house starts as peasants. Each tier MUST define a resident capacity and a list of needs:

| Tier | Capacity | Needs |
|---|---|---|
| Peasants | 4 | food |
| Citizens | 6 | food, planks |
| Merchants | 8 | food, planks, bread, tools |

A house's population grows towards its tier's capacity while that tier's needs are met. A house MUST report each need of its current tier as satisfied or unmet.

#### Scenario: New house starts as peasants

- **WHEN** a house finishes construction
- **THEN** its tier is peasants and its capacity is 4

#### Scenario: Peasants grow with food alone

- **WHEN** a peasant house shares a road network with a buffer holding food but no planks, and enough ticks pass for growth
- **THEN** its population increases

#### Scenario: Citizens cannot become merchants without tools

- **WHEN** a full citizen house has food, planks and bread in reach but no tools for 120 ticks
- **THEN** it stays citizens

### Requirement: Houses advance and decline between tiers

A house at full capacity whose next tier's needs are all met for 120 consecutive ticks SHALL move up one tier. A house that is past its grace (see "Houses decline only after a grace period") and whose current tier's needs are not all met for 120 consecutive ticks SHALL move down one tier (never below peasants), and its population MUST be reduced to the lower tier's capacity if it exceeds it.

#### Scenario: Full peasant house becomes citizens

- **WHEN** a peasant house with 4 residents shares a road network with a buffer holding food and planks for 120 ticks
- **THEN** the house becomes citizens with capacity 6

#### Scenario: Citizens with bread become merchants

- **WHEN** a citizen house with 6 residents shares a road network with a buffer holding food, planks, bread, tools and cloth for 120 ticks
- **THEN** the house becomes merchants with capacity 8

#### Scenario: Merchants without bread decline to citizens

- **WHEN** a merchant house with 8 residents has no bread on its road network for its grace of consumption intervals and then for 120 ticks while food and planks are available
- **THEN** the house becomes citizens and its population is at most 6

#### Scenario: Merchants without cloth decline to citizens

- **WHEN** a merchant house with 8 residents has no cloth on its road network for its grace of consumption intervals and then for 120 ticks while its other needs are available
- **THEN** the house becomes citizens and its population is at most 6

### Requirement: Taxes scale with tier

Tax income per resident SHALL be 1 for peasants, 2 for citizens and 4 for merchants, per tax interval.

#### Scenario: Merchant residents pay four times the peasant rate

- **WHEN** one tax interval passes with a single merchant house of 8 residents and no other population
- **THEN** the money balance increases by 32

### Requirement: Merchants consume tools

Merchant houses SHALL consume 1 tools per 8 residents (rounded up) each consumption interval, drawn from goods buffers on their road network like their other needs.

#### Scenario: Merchants consume tools

- **WHEN** the consumption interval elapses for a merchant house with 8 residents next to a buffer holding food, planks, bread and 5 tools
- **THEN** the buffer holds 4 tools

### Requirement: Merchants want their culture's luxury

Merchants SHALL need food, planks, bread, tools and their culture's luxury, eating 1 luxury per 8 residents per consumption interval. Peasants' and citizens' needs SHALL not depend on culture.

#### Scenario: East Asian merchants need tea

- **WHEN** the merchants' needs are read for the East Asian culture
- **THEN** they are food, planks, bread, tools and tea

#### Scenario: Old saves keep their satisfaction

- **WHEN** a house saved with the old per-good satisfaction keys is loaded
- **THEN** its satisfied goods match the old flags

### Requirement: House capacity can be modified

A house's capacity SHALL be its tier's capacity, minus 2 when smoky, plus 2 when energised, and never below 1. Growth, the full-capacity condition for advancing a tier and the clamp after declining SHALL use this capacity.

#### Scenario: Smoky peasants

- **WHEN** a peasant house stands 2 tiles from a fuelled steam engine
- **THEN** its capacity is 2

#### Scenario: Energised house is not full at 4

- **WHEN** an energised peasant house has 4 residents and food and planks in reach for 120 ticks
- **THEN** it stays peasants, because its capacity is 6

### Requirement: Player totals exclude rival houses

The city's total population, the residents counted for era research gates and the residents counted for goals SHALL include only player-owned houses.

#### Scenario: Total population

- **WHEN** player houses hold 30 residents and rival houses hold 50
- **THEN** the snapshot's total population is 30

#### Scenario: Era gate ignores rivals

- **WHEN** the player has 10 citizens' residents and a rival has 30 in the Antiquity age
- **THEN** Feudal Order (20 citizens) cannot be chosen

### Requirement: Houses decline only after a grace period

A house SHALL count, for each need that binds it, the consumption intervals in a row in which it drew less of that good than it needed. A need that does not bind it (cloth before Weaving, for example) MUST hold no count. A need that is drawn in full at a consumption MUST reset its count. A house is past its grace when any need that binds it has a count of at least the tier's decline grace (`HouseTier.declineGrace`, scaled by difficulty). Until then the house MUST keep its residents and its tier, and it MUST NOT grow while a binding need is unmet. A house with no residents has nothing to count: it is past its grace as soon as a binding need is unmet. A tier change MUST drop the counts and short flags of goods the new tier does not need.

#### Scenario: A short need does not decline a house within its grace
- **WHEN** a merchant house with 8 residents is short of tools for one consumption interval fewer than its grace, with its other needs available
- **THEN** it still has 8 residents and is still merchants after the decline interval and the tier change interval have passed

#### Scenario: A house declines once the grace has run out
- **WHEN** a merchant house with 8 residents stays short of tools for its grace of consumption intervals
- **THEN** it loses a resident when the grace runs out, another every 60 ticks, and drops to citizens 120 ticks after

#### Scenario: A recovered need resets the count
- **WHEN** a house short of tools for all but one of its grace's intervals draws tools in full, and is then short of them again for one interval fewer than its grace
- **THEN** it is not past its grace and keeps its residents

#### Scenario: Researching Weaving does not cut the grace short
- **WHEN** a merchant house has been short of cloth for its whole grace before Weaving is researched, and Weaving is then researched with cloth still short
- **THEN** its count for cloth starts at 1 at the next consumption and it keeps its residents and tier

#### Scenario: Growth waits during the grace
- **WHEN** a house below its capacity has an unmet need within its grace
- **THEN** its population does not grow and does not shrink

#### Scenario: An empty house falls at once
- **WHEN** a merchant house with no residents has an unmet need for 120 ticks
- **THEN** it becomes citizens

#### Scenario: Counts of needs the tier does not have are dropped
- **WHEN** a merchant house short of tools and food drops to citizens
- **THEN** its count and short flag for tools are gone and its count and short flag for food are unchanged

#### Scenario: A tier states its grace in the pack
- **WHEN** the core pack's tiers are read
- **THEN** each tier's `declineGrace` is the value its `Tier` item declares

#### Scenario: A tier without a grace waits one interval
- **WHEN** a pack declares a tier with no `declineGrace`
- **THEN** the generated tier has a decline grace of 1: a house declines after the first short consumption, as before, except that a good that left its reach between two draws now counts at the next draw instead of at once

#### Scenario: The generator rejects a grace below 1
- **WHEN** a pack declares a tier with `declineGrace: 0`
- **THEN** the generator exits with a failure that names the pack, the tier and the field

#### Scenario: The generator rejects a grace above 254
- **WHEN** a pack declares a tier with `declineGrace: 255`
- **THEN** the generator exits with a failure that names the pack, the tier and the field, because a house counts its short intervals up to 255 and Easy adds one

### Requirement: A good that costs a family its standing is reported

When a player's house of merchants falls back, the simulation SHALL report at most one good it was short of for its whole grace, naming the house and the good: the first of planks, bread, tools, cloth and the culture's luxury that no store of the player's holds and no route brings home. In an island game the luxury SHALL NOT be reported this way, and a fall that reports the luxury's own event SHALL report no other good. It SHALL report nothing when the house was short of food for its grace too.

The same good SHALL NOT be reported again within 6,000 ticks, and no good SHALL be reported within 600 ticks of the last notice, whichever good that named. When each good was last reported SHALL persist with the save; a save from before SHALL load as nothing reported. The rules for falling back SHALL stay as they are.

#### Scenario: A family that falls for want of bread is reported
- **WHEN** a house of merchants falls back after its grace without bread, and no store holds bread
- **THEN** one event names the house and bread

#### Scenario: One fall tells one good
- **WHEN** a house of merchants falls back short of planks, bread and tools
- **THEN** one event names planks, and none follows for that fall

#### Scenario: Hunger has its own word
- **WHEN** a house of merchants falls back short of food and bread
- **THEN** no good is reported

#### Scenario: A good in a store or on its way is not told
- **WHEN** a house falls back for want of bread while a store holds bread, or a route brings bread home
- **THEN** bread is not reported

#### Scenario: A good is told again after ten minutes
- **WHEN** another house falls back for want of bread within 6,000 ticks of the notice, and a third one after them
- **THEN** only the third is reported

#### Scenario: Another good does not follow right behind
- **WHEN** one house falls back for want of bread and another for want of tools within 600 ticks
- **THEN** only bread is reported

#### Scenario: Outside island games the luxury is told too
- **WHEN** a house of merchants in a game without islands falls back for want of beer
- **THEN** one event names the house and beer
