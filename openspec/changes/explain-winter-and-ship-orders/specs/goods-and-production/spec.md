## ADDED Requirements

### Requirement: The world knows whether food lasts the winter
For an island, the world SHALL answer how many of the player's operational farms reach a store by road, how many people they feed in winter, how many people live there, and whether the food in the island's stores and the farms' winter output cover every house's meals of a whole winter. It SHALL also answer whether winter is the main cause of a shortage: twice the houses' meals of a season are at most three times the farms' summer output of a season. The query SHALL NOT change the world.

#### Scenario: Three farms and eighteen people
- **WHEN** an island has 3 farms on the town's road, 18 residents and no food in its stores
- **THEN** the farms feed 7 people in winter, and food does not last

#### Scenario: A full store covers the winter
- **WHEN** the same island holds as much food as its houses eat in 6 meals
- **THEN** food lasts

#### Scenario: A farm without a road feeds nobody
- **WHEN** one of those farms has no road
- **THEN** 2 farms count, and they feed 5 people in winter

#### Scenario: Winter is the main cause
- **WHEN** an island has 3 farms on the town's road and 18 residents in three houses, who eat 54 food a season, and the farms make 45 in summer
- **THEN** winter is the main cause

#### Scenario: Far too few farms
- **WHEN** the same 18 residents have 1 farm, which makes 15 food in summer
- **THEN** winter is not the main cause

#### Scenario: An exact match counts
- **WHEN** an island has 4 farms on the town's road, which make 60 food in summer, and 30 residents in five houses of 6, who eat 90
- **THEN** winter is the main cause

#### Scenario: The forecast matches the winter
- **WHEN** an island whose food lasts by the narrowest margin, with farms beside the town center, runs through a winter
- **THEN** no house on it is short of food for longer than the first meal
