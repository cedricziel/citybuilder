## MODIFIED Requirements

### Requirement: Era techs need a thriving city

The era techs SHALL be Feudal Order (150, opens Medieval, needs 20 residents at citizens or above), Printing Press (9,000, needs Feudal Order, opens Renaissance, needs 20 merchants), Steam Power (400, needs Printing Press, opens Industrial, needs 40 merchants) and Electricity (600, needs Steam Power, opens Modern, needs 60 merchants). An era tech SHALL be choosable only when it opens the age right after the world's age and its residents condition holds when it is chosen.

#### Scenario: Era tech needs residents

- **WHEN** an Antiquity world with 19 citizens chooses Feudal Order
- **THEN** the choice is ignored

#### Scenario: Era tech with enough residents

- **WHEN** an Antiquity world with 20 citizens chooses Feudal Order
- **THEN** Feudal Order becomes the current research

#### Scenario: Era techs open one age at a time

- **WHEN** an Antiquity world with 20 merchants chooses Printing Press
- **THEN** the choice is ignored
