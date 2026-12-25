## ADDED Requirements

### Requirement: Every road beside a producer counts as its road
For "Buildings report what stops them", a producer's road SHALL reach a store when any road tile beside its footprint does. Only a producer with no such tile on any side SHALL report no route to storage. The same roads SHALL count for a warehouse, port or town center as the store.

#### Scenario: A producer beside a dead stub and a joined road reports no issue
- **WHEN** a farm touches a road tile that leads nowhere and, on another side, a road that reaches a warehouse
- **THEN** the farm has no issue

#### Scenario: A store beside a dead stub still counts
- **WHEN** a farm's road reaches the second of two separate roads beside a warehouse
- **THEN** the farm has no issue
