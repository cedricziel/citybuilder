## ADDED Requirements

### Requirement: A next goal follows First steps
In a free game, when every First step is done and no "Set sail" step is open, the guide's place SHALL show one card with the town's next goal. The goal SHALL be the merchants while the town has and had none and their goods are within reach in the current age. Otherwise it SHALL be the next age. In the last age no card SHALL show. The card SHALL fold, hide and make room as First steps does. It SHALL NOT show in chapters or in scenarios with goals of their own.

#### Scenario: First steps end
- **WHEN** a town of 30 citizens finishes the last First step and has only food all year round
- **THEN** the guide's place shows "Merchants 1/5" on an iPhone, and its card "Next goal: Merchants"

#### Scenario: Set sail comes first
- **WHEN** the next goal shows and a "Set sail" step opens
- **THEN** the "Set sail" card takes the place, and the next goal returns when it leaves

#### Scenario: Goods out of reach
- **WHEN** First steps are done in an age where one of the merchants' goods can't be made yet
- **THEN** the card shows the next age, not the merchants

#### Scenario: A chapter has its own goals
- **WHEN** a player plays a chapter
- **THEN** no next goal shows

#### Scenario: A hidden guide stays hidden
- **WHEN** a player who hid First steps finishes them
- **THEN** no card shows, and the More menu offers "Show Next Goal"

### Requirement: The goal lists what merchants need
The merchants' card SHALL have one row for food and one for each good that a house of citizens still needs to move up, from the same source as the house's own card. Each row SHALL say how to get the good with the buildings of the town's culture, and SHALL name a missing research. A tap SHALL lead to the first missing thing: the research, the building in the tray, the building with a problem, or "Set sail" for the luxury in island games. Rows SHALL be at least 44 points tall and never cut off.

#### Scenario: Cloth before its research
- **WHEN** Weaving is not researched
- **THEN** the row reads "Research Weaving, then sheep farm and weaver.", and a tap opens research at Weaving

#### Scenario: Cloth after its research
- **WHEN** Weaving is researched and the town has a sheep farm and no weaver
- **THEN** the row reads "Sheep farm and weaver.", and a tap opens the build tray at the weaver

#### Scenario: The luxury follows the culture
- **WHEN** a Mediterranean town reads the card
- **THEN** the title is "Next goal: Patricians" and the luxury row reads "Make wine"

#### Scenario: A stopped bakery
- **WHEN** the whole bread chain stands and the bakery has no workers
- **THEN** a tap on "Bake bread" goes to the bakery and opens its card

### Requirement: The opened guide card stays whole and uncovered
Where the guide folds into a capsule, a note card SHALL wait while the guide card is open, and SHALL come with its full time once the card is closed. A capsule, and a card on a wide screen, SHALL hold nothing back. A card taller than its room SHALL scroll to its last line above the controls along the bottom. No word of its title SHALL be split, at any text size. This holds for First steps, "Set sail" and the next goal.

#### Scenario: A note while the card is open
- **WHEN** winter nears while a player on an iPhone reads the opened card
- **THEN** no note covers it, and "Winter is coming" shows as the card closes

#### Scenario: The largest text on a small phone
- **WHEN** the card is opened on an upright iPhone at the largest text size
- **THEN** its last line can be scrolled above the bottom bar, and every word of its title is whole

### Requirement: Ticks come from the town
A good's row SHALL be ticked when a store of the player's holds it, or a recorded season shows it stored or used by houses. Food SHALL be ticked when the last recorded winter ended with food stored and no fewer residents than the autumn before. A tick SHALL stay for the session, except food's, which SHALL follow the last winter, as "all year round" has to stay true. When every row is ticked, the card SHALL say that a full house moves up soon. Nothing about the goal SHALL be saved with the town.

#### Scenario: The first bread
- **WHEN** the first bread reaches a store
- **THEN** "Bake bread" is ticked, and stays ticked when the houses eat it

#### Scenario: The first winter without loss
- **WHEN** autumn ends with 30 residents, and winter with 31 and food in store
- **THEN** "Food all year round" is ticked

#### Scenario: A winter with loss
- **WHEN** autumn ends with 30 residents and winter with 13
- **THEN** "Food all year round" stays open

#### Scenario: A later winter with loss
- **WHEN** "Food all year round" is ticked and a later winter ends with fewer residents than its autumn
- **THEN** the row loses its tick

### Requirement: An old town's goal shows where it stands
When a save is loaded, the goal and its ticks SHALL follow from the town and its recorded seasons, without a change to the save. A town that has merchants, or had them in a recorded season, SHALL see the next age. Loading SHALL NOT show the note for the first merchants or the banner for finished First steps.

#### Scenario: Lines long done
- **WHEN** a save is loaded whose town used bread and cloth 3 years ago and has no merchants
- **THEN** both rows are ticked at once, and no banner or note shows

#### Scenario: A town with merchants
- **WHEN** a save with 12 merchants is loaded
- **THEN** the card reads "Next goal: The Renaissance", with "20 merchants: you have 12"

#### Scenario: A save without statistics
- **WHEN** a save from before statistics is loaded, with bread in its store
- **THEN** bread is ticked, and food is open until a winter has passed without loss

#### Scenario: The last age
- **WHEN** a save in the modern age is loaded
- **THEN** no next goal shows

### Requirement: The first merchants get a note
When a house becomes the town's first of merchants while playing, a note card SHALL say so, name what their number opens, and lead to the house. The goal SHALL then become the next age, with one row for its residents and one for its research, and a tap on the research SHALL open it.

#### Scenario: The first house moves up
- **WHEN** the first house of a town moves up to merchants
- **THEN** the note "Your first merchants" shows with "Go to the house", and the card reads "Next goal: The Renaissance"

#### Scenario: The second house stays quiet
- **WHEN** a second house moves up
- **THEN** no note shows, and the row "20 merchants" counts its residents
