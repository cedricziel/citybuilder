## ADDED Requirements

### Requirement: The world knows whether food lasts the winter
For an island, the world SHALL answer how many of the player's operational farms reach a store by road, how many people they feed in winter, how many people live there, and whether the food in the island's stores and the farms' winter output cover every house's meals of a whole winter. It SHALL also answer whether the farms alone cover the meals in summer. The query SHALL NOT change the world.

#### Scenario: Three farms and eighteen people
- **WHEN** an island has 3 farms on the town's road, 18 residents and no food in its stores
- **THEN** the farms feed 7 people in winter, and food does not last

#### Scenario: A full store covers the winter
- **WHEN** the same island holds as much food as its houses eat in 6 meals
- **THEN** food lasts

#### Scenario: A farm without a road feeds nobody
- **WHEN** one of those farms has no road
- **THEN** 2 farms count, and they feed 5 people in winter

#### Scenario: The forecast matches the winter
- **WHEN** an island whose food lasts by the narrowest margin, with farms beside the town center, runs through a winter
- **THEN** no house on it is short of food for longer than the first meal
