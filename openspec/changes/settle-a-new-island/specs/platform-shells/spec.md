## ADDED Requirements

### Requirement: The goal card saves for an island
While an island is offered, the next goal card SHALL have one line at its foot with the island's name, the money the town has, the money it needs and a bar. When the town can pay, the line SHALL say so and turn green, and so SHALL the folded capsule. A tap SHALL lead to the island and its offer. When no goal is left, the line SHALL stand alone in the same place. The line SHALL NOT show while "Set sail" or First steps hold the place, or when the player hid the card.

#### Scenario: Saving
- **WHEN** Stillwick is offered at $10,000 and the till holds $5,640
- **THEN** the foot reads "Save for Stillwick" and "$5,640 of $11,000", with the bar at 51 percent

#### Scenario: Ready
- **WHEN** the till reaches $11,000 while the card is folded
- **THEN** the capsule is green, and the open card's foot reads "Settle Stillwick now"

#### Scenario: One place, one card
- **WHEN** a "Set sail" step opens while the town saves
- **THEN** the "Set sail" card holds the place alone, and the goal card returns with its line when that leaves

#### Scenario: The last age
- **WHEN** a town in the last age has an island to settle
- **THEN** the line shows alone in the card's place

### Requirement: Line and button stay in sight on a low screen
When the screen is too low for the whole goal card, its title and its foot SHALL stay fixed and the rows between them SHALL scroll. While the offer card is open and there is no room for both, the goal card and its capsule SHALL make way. When the offer card is too tall, the text above its button SHALL scroll and the button SHALL stay fixed. No tap area of either SHALL be cut off or covered.

#### Scenario: The foot on an iPhone SE on its side
- **WHEN** the goal card with five rows is open at 667 by 375 points, in German
- **THEN** the foot "Spare für Stillwiek" is wholly on screen without scrolling, and the last row can be scrolled to

#### Scenario: The button on an iPhone SE on its side
- **WHEN** the offer opens at 667 by 375 points with $11,640 in the till, in German
- **THEN** "Siedler schicken · $10.000" is wholly on screen without scrolling, clear of the top row and the bar, and can be tapped

#### Scenario: The largest text
- **WHEN** the offer opens at 667 by 375 points at the largest text size
- **THEN** the button is wholly on screen, and the text above it scrolls

### Requirement: The line leads on after paying
From sending on, the line SHALL show the first of these that is open: the settlers are under way; the settled island needs a port; its wood or planks can be brought home. A tap SHALL lead to the ship, to the port in the build tray, or to the island's port. After that it SHALL save for the next island, if one is left.

#### Scenario: After the landing
- **WHEN** Stillwick is settled, then gets a port, then a route that brings its wood home
- **THEN** the foot asks for the port, then for the route, and then saves for the next island at $16,000

### Requirement: The offer stands on the island
A tap on the line, on the island in "Ships & islands" or on an island to settle on the map SHALL move the map to the island's coast and show its offer card. The card SHALL say that nobody lives there, what old forest does, what the price pays for, and what stays in the till. Its button SHALL name the price. It SHALL NOT pause the game.

#### Scenario: What the player reads before paying
- **WHEN** the offer for Stillwick opens with $11,640 in the till
- **THEN** it shows old forest and its use, "$10,000", "Stays in your till $1,640", and the button "Send settlers · $10,000"

#### Scenario: Everything fits a small iPhone
- **WHEN** the offer and the goal card with its line show at 375 by 667 points, in English and German
- **THEN** no text is cut off, every tap area is at least 44 points, and both end above the bar

### Requirement: The offer says what is missing
When the town can't pay, the offer card SHALL show how much is missing, with the bar, in place of the button. For an island that is not offered yet, it SHALL name the island that comes first.

#### Scenario: Too early
- **WHEN** the offer opens with $5,640 in the till
- **THEN** it reads "$5,360 more and they can sail" and has no button to pay

#### Scenario: Another island comes first
- **WHEN** the player taps an island on the map that is to settle while Stillwick is offered
- **THEN** its card says that Stillwick comes first, and has no button to pay

### Requirement: The voyage can be called back in one tap
After sending, a card SHALL say that the settlers sail, about how long they need, and that calling them back returns the money. It SHALL offer "Follow ship" and "Call back". Closing it SHALL leave both on the ship's row in "Ships & islands". After calling back, a note SHALL name the money that came back.

#### Scenario: Call back
- **WHEN** the player taps "Call back" while the settlers sail
- **THEN** one command is sent, and the note says that $10,000 is in the till again

#### Scenario: From the list
- **WHEN** the card is closed and the player opens "Ships & islands"
- **THEN** the settlers' ship is in the list with a "Call back" button

### Requirement: The landing can be watched
When the settlers land, a note SHALL say so and offer "Watch". "Watch" SHALL move the map to the site, where the town center is being built. When it is finished, a card SHALL say that the island is the player's, what lies in the town center and that the ship stays, and offer "Build a port", which opens the build tray there. Without "Watch" the camera SHALL NOT move, and the same card SHALL wait until the player looks at the island. Loading a game SHALL show none of them again.

#### Scenario: Watch
- **WHEN** the player taps "Watch"
- **THEN** the map shows the building site, and "Stillwick is yours" follows when the town center stands

#### Scenario: The town goes on
- **WHEN** the player closes the note
- **THEN** the camera stays at home, and the goal card's foot reads "Stillwick: build a port"

### Requirement: The list names islands to settle
"Ships & islands" SHALL list the offered island after the player's islands, with "Nobody lives here", its use and its price, and a tap SHALL open its offer. While the town can pay, a row at the top SHALL say so. Islands that are not offered yet SHALL NOT be listed.

#### Scenario: The price in the list
- **WHEN** Stillwick is offered and the player opens the list
- **THEN** its row reads "Nobody lives here · old forest" and "$10,000", between the player's islands and the rivals'

#### Scenario: Old games
- **WHEN** a save from before this change is loaded
- **THEN** the list, the goal card and the map show no offer

### Requirement: New island games have islands to settle
The New Game dialog SHALL ask for islands to settle in every new island game, with or without rival towns. The line under "World" SHALL say that settlers can go to more islands later. A saved game SHALL stay as it is.

#### Scenario: A new island game offers an island
- **WHEN** the player starts a new game on "Islands"
- **THEN** an island is offered for settling
