## ADDED Requirements

### Requirement: The card of a cut-off store says why

The card of a warehouse or granary whose road doesn't reach the town SHALL read "Its road doesn't reach the rest of your town", that of a marketplace with nothing to stock it "Its road reaches nothing to stock it", each on two lines at most on an iPhone, in English and German.

#### Scenario: A cut-off warehouse

- **WHEN** the player selects a warehouse whose road leads nowhere
- **THEN** its card reads "Its road doesn't reach the rest of your town"

### Requirement: The placement bar names what a pending store lacks

For a pending warehouse or granary whose road doesn't reach the town the bar SHALL read "This road doesn't reach the rest of your town.", and for a marketplace with nothing to stock it "This road reaches nothing to stock it.". The road offer SHALL lead a cut-off store to a town center, marketplace or port, and a marketplace to what could fill it. Cut-off stores of an old town SHALL be named one card at a time, as other road problems are.

#### Scenario: A warehouse beside a road to nowhere

- **WHEN** a warehouse is pending beside road tiles that reach nothing
- **THEN** the bar reads "This road doesn't reach the rest of your town."
