## ADDED Requirements

### Requirement: A good's page in the stocks panel
On iPhone each good in the stocks panel SHALL be a button at least 44 points tall that opens the good's page in the same panel. The page SHALL show the good's icon, name and count, a back button and the close button. Back SHALL return to the list as it was. VoiceOver SHALL read each row as its label with both seasons' figures. No text SHALL be cut off in English or German.

#### Scenario: A tap opens the page
- **WHEN** the stocks panel shows planks and the player taps them
- **THEN** the panel shows the planks' page, and Back shows the list again

#### Scenario: Closing forgets the page
- **WHEN** the player closes the panel on the planks' page and opens Stocks again
- **THEN** the list shows

### Requirement: The page says who used the good
The page SHALL list, for the running season and the last finished one, what the town made and bought, what houses, workshops and building sites used, and what it sold. Rows with no units in either season SHALL be left out, and the last season's column before one has finished. With more than one island of the player's, the page SHALL say that the figures count all of them.

#### Scenario: Houses used the planks
- **WHEN** houses used 16 planks last season and 17 in this one, and no workshop used any
- **THEN** the page shows "Houses" with 17 and 16 and no row for workshops

#### Scenario: The sawmill used the wood
- **WHEN** the sawmill used 40 wood this season
- **THEN** the page of wood shows "Workshops" with 40

#### Scenario: The first season
- **WHEN** no season has finished yet
- **THEN** the page has one column, "This season"

#### Scenario: Nothing happened yet
- **WHEN** a good was neither made, bought, used nor sold in both seasons
- **THEN** the page reads "Nothing came in or went out this season or last"

### Requirement: The page names waiting building sites
When building sites of the player's on the current island wait for the good, its page SHALL say how many wait and for how many units.

#### Scenario: One house waits for planks
- **WHEN** one house on the island waits with 0 of 4 planks
- **THEN** the planks' page reads "1 building site waits for 4 planks"
