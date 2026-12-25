## ADDED Requirements

### Requirement: A building site says what it waits for
The card of the player's building site that waits for materials SHALL show, under its progress bar, a line for each missing good with its icon, what the site has and what it needs, such as "Waiting for planks: 0 of 4". VoiceOver SHALL read the lines after the progress. The lines SHALL go as soon as the site has everything. No text SHALL be cut off in English or German.

#### Scenario: A house without planks
- **WHEN** the player selects a house that waits with 0 of 4 planks
- **THEN** its card reads "Waiting for planks: 0 of 4"

#### Scenario: Two goods are missing
- **WHEN** a site has 1 of 4 wood and 0 of 1 planks
- **THEN** its card shows a line for wood and a line for planks

#### Scenario: A site under way has no such line
- **WHEN** a site has all its materials
- **THEN** its card shows the progress bar only

### Requirement: A waiting site's card says what helps
Under the missing goods the card SHALL say for the first one whether it is made on the island. If every operational building on the island that makes it has no road, no route to storage or no trees in reach, the card SHALL say that the work has stopped and name one of them, the oldest, and SHALL have the "To the market" button where the island's market sells the good. Missing inputs MUST NOT count as stopped, or the text would flicker. Otherwise, if it is made there, the card SHALL say that the next delivery comes here first, or that an older site is served first when one waits for the same good. If not, it SHALL name a building the player may place that makes it and, where the island's market sells the good, have a "To the market" button at least 44 points tall that opens the market with that good first and open. Without such a market the card MUST NOT tell the player to buy there.

#### Scenario: Nobody makes planks
- **WHEN** a house waits for planks on an island with a town center and no sawmill
- **THEN** the card names the sawmill and has the button, and the button opens the market with planks first and open

#### Scenario: No market sells the good
- **WHEN** a site waits for a good on an island without a town center, or for a good the market doesn't sell, such as iron
- **THEN** the card names the building without sending the player to the market, and has no button

#### Scenario: The only sawmill has stopped
- **WHEN** a house waits for planks and the island's only sawmill has no road, even with an older house waiting
- **THEN** the card reads "Made on this island, but the work has stopped. Check: Sawmill." and has the button where the market sells planks

#### Scenario: One sawmill works and one has stopped
- **WHEN** a house waits for planks, one sawmill has no road and another is only short of wood
- **THEN** the card reads "Made on this island. The next delivery comes here first." and has no button

#### Scenario: A sawmill stands on the island
- **WHEN** a house waits for planks and the island has an operational sawmill
- **THEN** the card reads "Made on this island. The next delivery comes here first." and has no button

#### Scenario: An older site waits for the same good
- **WHEN** two houses wait for planks on an island with an operational sawmill and the player selects the one placed second
- **THEN** the card reads "Made on this island. An older building site is served first."

### Requirement: The placement bar says that a site will wait
When a building may be placed but its island is short of a material, the placement bar SHALL say before the confirmation that the building can start and which amounts it will wait for. That line and the short count SHALL be amber. Red SHALL be used only when the placement is refused. The buttons MUST NOT move when the line appears.

#### Scenario: A house without planks can start
- **WHEN** a house is pending on an island that has a sawmill and no planks
- **THEN** the bar reads "You can start. It waits for 4 planks", "0 of 4" is amber, and the check mark is on

#### Scenario: A refused house stays red
- **WHEN** a house is pending on an island that has no planks and no sawmill
- **THEN** the bar's reason and count are red and the check mark looks off
