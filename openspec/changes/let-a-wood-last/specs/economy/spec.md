## ADDED Requirements

### Requirement: Towns without the market stay solvent on Normal

A scripted town SHALL stay solvent on Normal when it does not trade at its town center's market and follows no guide. The town is the one of "Early solvency with the market", on archipelago seeds 0 to 29 for 4,000 ticks. It is where wood that comes too late shows first: the first farm waits for it.

#### Scenario: No town goes bankrupt without the market
- **WHEN** such a town plays archipelago seeds 0 to 29 on Normal for 4,000 ticks without trading at its market
- **THEN** none of the games ends in bankruptcy
