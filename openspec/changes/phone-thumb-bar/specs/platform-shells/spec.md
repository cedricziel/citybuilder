## MODIFIED Requirements

### Requirement: Adaptive HUD per idiom
The HUD SHALL adapt its layout to the shape of the screen on iPhone, iPad and Mac. When the view is wider than tall, the build controls MUST sit in a rail on the left edge; otherwise they MUST sit in a dock along the bottom edge. A status pill SHALL sit at the top center and the menu buttons (Goals, Research, Standings, Routes, Settings) at the top right; on a phone in portrait the menu buttons MUST fold into a single More menu. The HUD SHALL keep an 8 point margin inside the safe area on a phone and 16 points elsewhere. On a phone the build controls SHALL be the thumb bar (see "Thumb bar on iPhone"), whose rail hides its labels and whose speed control is a single button, and the status pill SHALL be a row without controls (see "Top row on iPhone"). Layouts MUST share underlying SwiftUI views from `CityUI` and differ only in placement and chrome.

#### Scenario: iPad sidebar HUD
- **WHEN** the HUD lays out in a landscape view 1180 points wide and 820 points tall
- **THEN** the build controls are placed in the left rail with all three categories visible

#### Scenario: iPhone compact HUD
- **WHEN** the HUD lays out in a portrait view 390 points wide and 844 points tall
- **THEN** the build controls are placed in the bottom thumb bar with the build tray closed

#### Scenario: Phone portrait folds the menus
- **WHEN** the HUD layout is made for a phone in a portrait view and for a phone in a landscape view
- **THEN** the portrait layout folds the menu buttons into a More menu and the landscape layout does not

#### Scenario: Mac HUD with menu bar
- **WHEN** the app runs on Mac
- **THEN** primary actions are exposed both in the on-screen HUD and in the macOS menu bar

### Requirement: Status pill and stocks tray

The status pill SHALL show the date, money, population, the current island's name and the speed control. Tapping the island name SHALL open the island's stocks tray under the pill, and tapping it again SHALL close it. On iPhone the pill SHALL have no controls, and the thumb bar's Stocks button SHALL open and close the tray, as the panel of "Stocks panel on iPhone". The tray MUST be closed when a session starts, and MUST stay empty on a rival's island.

The HUD MUST NOT grow wider than the screen. Where the menus fold into More, More SHALL stay fully visible: the status pill gives way, the island name first, and money is never shortened. Except on iPhone, while the First steps capsule shows, the tray SHALL drop columns to fit beside it, and the capsule SHALL shorten to fit while the tray is open. Opening the tray SHALL collapse an expanded First steps card, and expanding the card SHALL close the tray.

#### Scenario: Six-digit money leaves More on screen
- **WHEN** the treasury holds $999,085 on a phone 375 points wide
- **THEN** the status pill and More both fit on the screen

#### Scenario: Tray beside the capsule
- **WHEN** the player opens the tray on a phone while the First steps capsule shows
- **THEN** the tray takes three columns above the thumb bar and the capsule keeps its place

#### Scenario: Island name toggles the stocks tray
- **WHEN** the camera is on an island holding 12 wood and the player taps the island name on an iPad
- **THEN** the stocks tray lists wood 12
- **WHEN** the player taps the island name again
- **THEN** the stocks tray is empty

### Requirement: Build categories, rail and drawers

The build controls SHALL offer three categories, Town, Gather and Craft, followed by Road and Demolish. Every player-buildable kind except the road MUST belong to exactly one category. Tapping a category SHALL open its drawer, which lists the category's visible kinds with their sprite, name, cost and lock state; tapping the open category again SHALL close it. Picking a kind in the drawer SHALL arm that tool and close the drawer. A locked kind MUST be shown dimmed with a lock and MUST NOT arm. Arming any build or demolish tool SHALL clear the selection. Opening a sheet SHALL close the drawer. On iPhone one tray SHALL take the place of the three drawers (see "Build tray on iPhone"), and picking a kind SHALL leave it open. With no drawer open, the category of the armed kind SHALL be highlighted. On the Mac the keys 1, 2 and 3 SHALL open the Town, Gather and Craft drawers, R SHALL arm the road and X SHALL arm demolish.

#### Scenario: Kinds sort into categories
- **WHEN** the category of the house, the lumberjack hut, the sawmill and the road is queried
- **THEN** they are Town, Gather, Craft and none

#### Scenario: Every buildable kind has one category
- **WHEN** the categories of every palette kind other than the road are queried
- **THEN** each kind has a category, and the three drawers together list each kind once

#### Scenario: Picking a drawer tile arms and closes
- **WHEN** the player opens the Craft drawer on an iPad and picks the sawmill
- **THEN** the sawmill tool is armed, no drawer is open, and Craft is highlighted

#### Scenario: Locked drawer tile does nothing
- **WHEN** the player opens the Gather drawer on an iPad and picks the mine before Mining is researched
- **THEN** no tool is armed and the Gather drawer stays open

#### Scenario: Arming clears the selection
- **WHEN** a building is selected and the player arms the road
- **THEN** nothing is selected

#### Scenario: Rail hotkeys
- **WHEN** the rail's hotkeys are queried
- **THEN** Town is 1, Gather is 2, Craft is 3, Road is R and Demolish is X

### Requirement: Town center market panel

Selecting a player town center SHALL show a market section in the inspector's details. It SHALL list, in catalog order, every good the market sells (a non-zero buy limit) and every good with a non-zero limit that the island holds or produces or that the player traded this season, as "Wood — buy $6 (10 left) · sell $2 (20 left)", leaving out a side whose limit is 0. The other goods with a non-zero limit SHALL be collapsed under an "Other goods (N)" button, which shows them, in catalog order, when chosen. Each row SHALL offer Buy 1, Buy 5, Sell 1 and Sell 5, each enqueueing the matching market command for that town center. A Buy button SHALL be disabled when nothing is left to buy, no storage on its island has room for the good, or the balance is below the price. A Sell button SHALL be disabled when nothing is left to sell or the island holds none of the good. Every button SHALL be disabled after the game is over. A rival's town center SHALL show no market.

#### Scenario: Town market rows
- **WHEN** the player selects their town center at the start of a season with $1,000
- **THEN** the market's first row reads "Wood — buy $6 (10 left) · sell $2 (20 left)" and the tools row, under Other goods, reads "Tools — sell $15 (20 left)"

#### Scenario: Goods the island cannot use are collapsed
- **WHEN** the player selects their town center in a new Northern European game
- **THEN** wood is among the visible rows, and Wine, Tea and Coffee are listed only under Other goods

#### Scenario: Goods the island holds are shown
- **WHEN** the island holds 3 tools
- **THEN** the tools row is among the visible rows

#### Scenario: Goods the island produces are shown
- **WHEN** an operational producer of tools on the player's island
- **THEN** tools are among the visible rows

#### Scenario: A good sold out this season stays visible
- **WHEN** the island holds no tools, produces none, and the player sold tools this season
- **THEN** tools stay among the visible rows instead of collapsing under Other goods

#### Scenario: Buy button enqueues a market command
- **WHEN** the player taps Buy 5 on the wood row of their town center
- **THEN** a `marketBuy` command for that town center, wood and 5 is enqueued

#### Scenario: Buy disabled at the limit
- **WHEN** the player has bought 10 wood this season
- **THEN** both wood Buy buttons are disabled

#### Scenario: Buy enabled while a warehouse has room
- **WHEN** the player's town center is full and a warehouse on its island has room
- **THEN** the wood Buy buttons are enabled

#### Scenario: Sell disabled without stock
- **WHEN** the player's island holds no iron
- **THEN** both iron Sell buttons are disabled

#### Scenario: Market locked after game over
- **WHEN** the game is over and the player selects their town center
- **THEN** every market button is disabled

#### Scenario: No market at a rival town center
- **WHEN** the player selects a rival's town center
- **THEN** the inspector shows no market section

### Requirement: Placement bar on iPhone

While a building waits for confirmation on an iPhone, one placement bar SHALL replace the build rail or dock, the tool strip and, in landscape, the minimap. It SHALL show the building's picture, name, price and materials, then a cancel button and a confirm button. A material the island holds too little of SHALL read as "4 of 6", in red when the placement is refused and in amber when the building will wait for it. The bar SHALL lie along the bottom edge in portrait and 372 points wide in the bottom trailing corner in landscape, 8 points inside the safe area.

While the site is refused, the reason SHALL sit on top of the bar and grow upwards, so the buttons never move, and the confirm button SHALL look disabled yet stay tappable. The bar replaces the rejection banner and the buttons beside the ghost. Both buttons MUST be at least 44 × 44 points with 8 points between them.

For 0.35 seconds after the bar appears or leaves, the bottom edge MUST ignore taps. Where the confirm and cancel buttons were, and 12 points around them, taps MUST be swallowed for 1 second after the bar leaves, and a swallowed tap SHALL start that second again, so a second tap cannot arm Demolish or Road. The rest of the build controls work after 0.35 seconds, a new pending placement frees those places at once, and VoiceOver is not shielded. When the bar would cover the ghost or its arrows, the camera SHALL move so both stay visible, over 0.3 seconds, or at once with Reduce Motion. The bars SHALL slide and fade, or only fade with Reduce Motion.

After the phone turns while a placement is pending, the camera MUST move so the ghost and its arrows lie below the top bar, inside the safe area and clear of the bar, wherever the ghost ended up. A pan by hand SHALL stay, even when it took the ghost off screen; the confirm button then shows the ghost before it builds (see "Confirming a building out of view shows it first"). Tapping the picture SHALL open the build tray (see "Changing the building while placing").

VoiceOver SHALL read the building with its price and materials as one element with Place and Cancel actions, and SHALL announce the reason a site is refused. iPad, Mac and Apple TV keep their controls.

#### Scenario: The buttons stay put when the reason appears

- **WHEN** the bar is laid out with and without a refusal reason on a 375 × 667, 402 × 874, 874 × 402 or 667 × 375 screen
- **THEN** cancel and confirm have the same frames, at least 44 × 44 points and 8 points apart, inside the safe area

#### Scenario: Missing materials read as have of need

- **WHEN** a warehouse waits on an island that holds no planks
- **THEN** the bar reads "0 of 6" for the planks, marked short, and names the shortfall as its reason

#### Scenario: Confirm on a refused site keeps the ghost

- **WHEN** the player taps confirm on a site they cannot pay for
- **THEN** the ghost stays, no command is enqueued and the refusal is given again

#### Scenario: A second tap right after the swap does nothing

- **WHEN** a button on the bar is tapped 0.34 seconds after it appeared
- **THEN** nothing is placed or cancelled, and a tap 0.36 seconds after it appeared works

#### Scenario: A second tap where confirm was is swallowed

- **WHEN** the player taps confirm or cancel and taps the same place 0.45 or 0.7 seconds later
- **THEN** no build tool is armed by it, while another build button tapped 0.4 seconds after the bar left works

#### Scenario: The map moves a covered ghost above the bar

- **WHEN** a pending ghost lies where the bar covers it
- **THEN** the camera moves until the ghost and its arrows are clear of the bar

#### Scenario: Turning the phone brings a ghost back from any edge

- **WHEN** the phone turns, either way, and the pending ghost would lie past an edge of the new screen
- **THEN** the camera moves until the ghost and its arrows are fully in the visible area, clear of the bar

### Requirement: HUD chrome caps Dynamic Type
The HUD's chrome (the status pill, the More and menu buttons, the First steps capsule, the coachmark, the build bar and its drawer tiles, the thumb bar, the build tray's tiles, the tool strip, the pause strip, the session banner and the building card) SHALL stop growing at the `accessibility1` text size. Icon buttons SHALL NOT scale with the text. One-line labels SHALL shrink and then truncate rather than wrap, and a word MUST NOT break across lines. Sheets and panels SHALL keep scaling with the text.

#### Scenario: Chrome stays on screen at the largest text
- **WHEN** the text size is accessibility 5 on an iPhone in portrait
- **THEN** the More button, the First steps capsule and the coachmark keep their `accessibility1` size, and no word in them breaks

### Requirement: Inspector callout width

The inspector callout SHALL be 220 points wide on iPad and Mac, 264 points wide on iPhone, and 520 points wide on Apple TV, so its lines stay readable from across the room. On iPhone in portrait the docked callout SHALL fill the width between the HUD's margins instead.

#### Scenario: Inspector callout width per idiom
- **WHEN** the HUD idiom is phone, pad, mac or tv
- **THEN** the callout beside a building is 264, 220, 220 and 520 points wide

#### Scenario: Docked callout fills the width
- **WHEN** a building is selected on an iPhone 402 points wide in portrait
- **THEN** the callout is 386 points wide

### Requirement: Inspector callout beside the building

On iPhone in portrait the callout SHALL dock above the thumb bar (see "Docked callout on iPhone"). Everywhere else, selecting a building SHALL show the inspector as a callout next to it: 14 points right of the building's edge when the build controls are in the rail, 12 points below it when they are in the dock. When that side has no room the callout MUST flip to the other side, and it MUST stay inside the area the status pill, menus, rail and dock leave free; only an open callout that a banner along the bottom moves up MAY reach past that area's top. A callout that opens MUST also stay clear of the open stocks tray and a session banner wherever a part of that area below, above or beside them holds it; where none does, as with tray and banner together on a short landscape phone, they draw over it. In a free area under 260 points tall the header scrolls with the details, so the footer stays on screen. While the callout stays open on the same building, with the same camera, screen size and Details state, lines that come and go, such as a warning, and a session banner that comes and goes, MUST NOT move its buttons, except as below. The card grows and shrinks above its footer, and its scrolling list gives way but keeps about one row, 44 points; where neither the room above the card nor its list can give enough for a warning, the buttons move by what is missing. A session banner from the top draws over the card, which stays and shortens its list, unless it reaches the footer: then the card MUST clear it. A list with buttons (a town center's market, a port that brings goods home, or a commission, export or Route-from-here control) MUST NOT shorten for it, so its rows stay where they are and the banner takes the taps; on Apple TV, and once the game is over, it shortens like any other. A session banner along the bottom that reaches the footer moves the card up by the overlap; where the footer is in two rows, it moves by at least the footer's height and half a 44 point touch area, so that Demolish takes no tap where another button was. When the banner goes, the buttons MUST be where they were. A house's or producer's callout that shows no warning yet SHALL open at least 90 points under the free area's top where it still fits there, so it has that room to grow. This room MUST NOT move a callout that stands above its building down from its place; where that leaves less room than a warning needs, the buttons move by what is missing. The callout SHALL show the building's name with a house's tier beside it, a residents meter for a house, and its key lines: residents for a house, its needs shown as chips instead of a line (see "Callout shows goods as icons"), then, below its top tier, "Next: <tier> need <goods>" naming the goods the next tier needs that its own tier does not, otherwise state and road, followed by a "Problem:" line naming the building's issue when it has one, shown with a warning symbol. Details SHALL show every other inspector line and control, and stays open for the session once chosen. On iOS and iPadOS, a map tap while a town center's market shows SHALL close Details and then select as any map tap does. A button in the callout that is off SHALL be drawn clearly lighter than one that works, its text still readable on the paper. On iOS and iPadOS, Details and Demolish SHALL take taps, and give VoiceOver a frame, at least 44 points wide and tall, without changing how the callout looks and without one covering another's. A Demolish that demolishes without asking (see "Demolish asks first") MUST take no tap outside the card; in two rows it is then as tall as the card's padding and the gap between the rows allow, about 30 points. The callout SHALL offer Demolish for the player's buildings, which demolishes the selected tile as in "Demolish asks first" and clears the selection once the demolish command is enqueued.

#### Scenario: A button that is off is faded
- **WHEN** a town center holds none of a good its market buys, or the treasury can't pay for "Clear ruins" or "Commission art"
- **THEN** the button is drawn lighter than it is while it works

#### Scenario: A callout button has a 44 point target
- **WHEN** the callout's footer is in one row, or in two, and Demolish asks first
- **THEN** Details and Demolish each take taps in an area of at least 44 by 44 points, and no two areas overlap

#### Scenario: A Demolish that does not ask stays inside the card
- **WHEN** the callout shows a road, ruins or a burning building
- **THEN** Demolish takes no tap outside the card, in an area 44 points tall in one row and about 30 in two

#### Scenario: A warning does not move the callout's buttons
- **WHEN** a house's callout is open beside or below its building, or above it with room to grow or a list to give, and its shortage warning appears, goes and appears again
- **THEN** Details and Demolish stay where they were, and the card grows and shrinks above them

#### Scenario: A banner from the top leaves the callout's buttons
- **WHEN** a house's callout is open and a session banner comes up above its footer and goes again
- **THEN** Details and Demolish stay where they were

#### Scenario: A banner from the top lies over a list with buttons
- **WHEN** the town center's market or a port's callout is open and a session banner comes up over its top and goes again
- **THEN** the card's top and the rows of its list stay where they were

#### Scenario: A banner along the bottom moves the callout up
- **WHEN** a session banner along the bottom reaches the footer of an open callout
- **THEN** the footer stands above the banner, Demolish takes no tap where another button was, and the buttons are back when the banner goes

#### Scenario: A callout is not moved onto its own building
- **WHEN** a house's callout stands above the house, with its warning already showing or less than 90 points under the free area's top
- **THEN** it stands where it would without any room kept above it

#### Scenario: Callout title and key lines
- **WHEN** the player selects a peasant house with 2 of 4 residents
- **THEN** the inspector title is "House", its tier is "Peasants", its residents fill is one half, its key lines start with "Residents: 2/4", it shows a food need chip and it has no "Needs:" line

#### Scenario: Callout key lines for other buildings
- **WHEN** the player selects a lumberjack hut
- **THEN** its key lines start with its "State:" and "Road:" lines

#### Scenario: Callout names what stops a building
- **WHEN** the player selects a farm with no road beside it
- **THEN** the inspector's problem is "No road: connect it to a road" and its last key line is "Problem: No road: connect it to a road"

#### Scenario: Problem text for every building issue
- **WHEN** the inspector describes each building issue
- **THEN** no route to storage reads "Its road doesn't reach a warehouse or the town center", no trees in reach reads "No forest within 2 tiles: build a forester beside it", no room to plant reads "No open grass within 2 tiles to plant", missing wood and grain reads "Waiting for wood, grain" and output stuck on bread reads "Output stuck: no room for bread"

#### Scenario: Callout flips at the edge
- **WHEN** a 220 by 120 point callout is placed for a building 14 points from the right edge of an 844 by 390 point view in the rail layout
- **THEN** the callout sits left of the building

#### Scenario: Callout stays on screen
- **WHEN** a 220 by 120 point callout that cannot warn is placed for a building at the top of the free area in the rail layout
- **THEN** the callout's top edge sits on the free area's top edge

#### Scenario: Callout clears the open stocks tray
- **WHEN** the stocks tray is open on an iPad and the player selects a building
- **THEN** the callout does not overlap the tray

#### Scenario: A map tap closes the town market
- **WHEN** the town center's Details are open on an iPhone and the player taps the map
- **THEN** Details are closed, the tapped tile is selected and no command is enqueued

#### Scenario: Demolish from the callout
- **WHEN** the player selects their house, taps Demolish in the callout and confirms
- **THEN** a demolish command for the house's tile is enqueued and nothing is selected

#### Scenario: Callout names the next tier's needs

- **WHEN** the player selects a citizens' house in a Northern European town, then a peasants' house, then a merchants' house
- **THEN** the first two have the key lines "Next: Merchants need bread, tools, beer" and "Next: Citizens need planks", and the merchants' house has no "Next:" line

### Requirement: Road callout keeps off neighbours
When the callout of a selected road would cover a building within three tiles, it SHALL move to the opposite side or to a side of the road that covers none; when no side is clear it SHALL keep its usual side. A callout docked on iPhone in portrait SHALL keep its place, because it stands beside no tile.

#### Scenario: Callout keeps off a neighbouring building
- **WHEN** the road's usual callout side covers a farm and the opposite side is clear
- **THEN** the callout takes the opposite side

#### Scenario: A road's neighbours are the buildings beside it, not the road network
- **WHEN** a road in a run of roads is selected beside a farm
- **THEN** the buildings the callout avoids are the farm alone, and no road

#### Scenario: Other selections have no neighbours to avoid
- **WHEN** a farm is selected
- **THEN** the callout avoids nothing

#### Scenario: Callout keeps its usual side when no side is clear
- **WHEN** every side of the road would cover a building
- **THEN** the callout keeps its usual side

### Requirement: Parchment panels

The inspector callout and its pointer, the build drawer, the build tray, the Statistics sheet and the history and age banners SHALL share one parchment surface: paper #EDDDB3, a 2-point edge #6B4A29 and ink #3D2914, with panel titles in the system serif design. Parchment panels SHALL draw in the light appearance whatever the system appearance, so their text keeps its contrast on the paper. The build rail, thumb bar, status pill, stocks, pause strip, HUD buttons and minimap SHALL stay on glass.

#### Scenario: Shared parchment colours
- **WHEN** the parchment style is read
- **THEN** its paper is #EDDDB3, its edge #6B4A29 and its ink #3D2914

#### Scenario: Parchment in dark mode
- **WHEN** the system appearance is dark and the inspector callout shows
- **THEN** the callout draws on the same paper with dark ink

### Requirement: Touch placement hint
On an iPad, the tool strip's hint for a building other than a road SHALL read "Tap to position, then tap ✓ to place". On an iPhone it SHALL read "Tap, then ✓", so the line fits beside the material costs on a 375-point phone in English and German. When the hint ends with the count a lumberjack hut's or forester's site would reach, it SHALL read "Tap to position" before the count on both. A road's hint SHALL read "Tap or drag to place road". The Mac and Apple TV hints do not change. On an iPhone the caption SHALL take up to two lines, so a first-hour guide warning after the hint is not cut off.

#### Scenario: The guide's warning wraps on a phone
- **WHEN** the guide shows, no farm stands and the house tool is armed on a 375-point phone
- **THEN** the caption takes a second line for "No farm yet: residents need food", and the build tray does not move

#### Scenario: A road hint keeps tap or drag on touch
- **WHEN** the road tool is armed on a phone
- **THEN** the hint reads "Tap or drag to place road"

#### Scenario: A hut's hint is short enough for its count
- **WHEN** a lumberjack hut is armed on a phone at a site that reaches 9 trees
- **THEN** the hint reads "Tap to position · 9 trees in reach"

#### Scenario: The phone's hint is short beside the costs
- **WHEN** the house tool is armed on a 375-point phone
- **THEN** the hint reads "Tap, then ✓" and is whole beside the planks and wood costs

## REMOVED Requirements

### Requirement: Phone date chip
**Reason**: the date is part of the iPhone's top row, so a second place for it takes map space for nothing.
**Migration**: "Top row on iPhone" shows the date and says when it hides. The event chip keeps its place under the row, at the left edge.

## ADDED Requirements

### Requirement: Build tray on iPhone
On iPhone the build controls SHALL open one tray that lists the visible kinds of every category, in category order with a separator between categories. In portrait it SHALL be one row above the build controls that scrolls sideways; in landscape, one column beside the rail and below the top row that scrolls up and down. A category button SHALL scroll its first tile to the leading edge, and the category of the leading tile SHALL be highlighted.

#### Scenario: The tray lists every category in order
- **WHEN** the build tray is made for a new Northern European game on a phone
- **THEN** it lists the Town kinds, then the Gather kinds, then the Craft kinds, each kind once

#### Scenario: A category button jumps to its tiles
- **WHEN** the tray shows the Town tiles and the player taps Craft
- **THEN** the first Craft tile is the leading tile and Craft is highlighted

#### Scenario: Scrolling moves the highlight
- **WHEN** the player scrolls the tray until a Gather tile is the leading tile
- **THEN** Gather is highlighted

#### Scenario: The highlighted category jumps back after scrolling
- **WHEN** the player scrolls past the first Town tile, with Town still highlighted, and taps Town
- **THEN** the tray stays open with the first Town tile leading

### Requirement: Build tray tile size
A build tray tile SHALL be 80 points tall, with 8 points between tiles. Its width SHALL be a quarter of what is left of the screen's width after 87 points, rounded down, at least 72 and at most 84 points. The tray SHALL cut off the last tile it shows, so the player can see that it scrolls: in portrait, at least 24 points of a fifth tile SHALL show, also after a jump to a category.

#### Scenario: Tile width follows the screen
- **WHEN** the tray is laid out on screens 375, 390, 393, 402 and 430 points wide
- **THEN** its tiles are 72, 75, 76, 78 and 84 points wide, and at least 24 points of a fifth tile show on each with a category's separator at the leading edge

### Requirement: Build tray marks what is missing
An unlocked build tray tile SHALL show the building's picture, name and price. When the island under the camera lacks a material the building needs, the tile SHALL show the first missing good's icon on a dark red badge in place of the output badge. The price SHALL turn red only when the treasury cannot pay it. VoiceOver SHALL name the missing goods. A tile with something missing SHALL still arm its tool.

#### Scenario: A missing material shows on the tile
- **WHEN** a sawmill needs wood and planks and the island holds enough wood but no planks
- **THEN** the sawmill's tile shows the planks icon on the red badge and its price is not red

#### Scenario: Too little money turns the price red
- **WHEN** the treasury holds $20 and the house costs more
- **THEN** the house's price is red

#### Scenario: A tile with missing materials still arms
- **WHEN** the player picks a tile that shows a missing good
- **THEN** its tool is armed

### Requirement: Locked tiles in the build tray
A locked build tray tile SHALL show its picture greyed, a lock in the corner, and the name of the tech it needs in full-contrast ink where an unlocked tile shows its price. Tapping it MUST NOT arm a tool or close the tray. VoiceOver SHALL read the tile as the building's name and "Needs <Tech>".

#### Scenario: A locked tray tile names its tech
- **WHEN** the tray lists the mine before Mining is researched
- **THEN** its tile reads "Mining" beside a lock and shows no price

#### Scenario: A locked tray tile does nothing
- **WHEN** the player taps the locked mine
- **THEN** no tool is armed and the tray stays open

### Requirement: Build tray stays open
On iPhone, picking a kind SHALL arm its tool, highlight its tile and leave the tray open. While a placement is pending the placement bar SHALL take the place of the tray and the build controls; confirming or cancelling SHALL bring the tray back at the same scroll position with the tool still armed. A placement started from the tile menu with the tray closed SHALL return to the closed tray.

#### Scenario: A second house takes two taps
- **WHEN** the player has just confirmed a house from the tray, then taps a free tile and the checkmark
- **THEN** a second house is enqueued without another tap on the tray

#### Scenario: Cancel brings the tray back
- **WHEN** the player cancels a placement started from the tray
- **THEN** the tray is open at the same tiles, the same tool is armed and nothing is enqueued

#### Scenario: The tile menu leaves no tray
- **WHEN** the player starts a placement from the long-press menu with no tray open and confirms it
- **THEN** no tray is open and no tool is armed

### Requirement: Closing the build tray
Closing the iPhone's build tray SHALL drop the tool armed from it. Arming Road or Demolish, selecting a tile and opening a sheet SHALL close the tray. Opening the tray SHALL put away an armed Road or Demolish, so that a map tap beside the tray neither lays road nor demolishes. While a placement is pending, opening a sheet MUST leave the placement, its tool and the tray behind it as they are.

#### Scenario: Closing drops the tool
- **WHEN** the tray is open with the house armed and the player closes it
- **THEN** no tray is open and no tool is armed

#### Scenario: Road closes the tray and stays armed
- **WHEN** the tray is open with the house armed and the player taps Road
- **THEN** the tray is closed and the road tool is armed

#### Scenario: Opening the tray puts Road and Demolish away
- **WHEN** Road or Demolish is armed and the player taps a category
- **THEN** the tray opens, no tool is armed and a map tap enqueues nothing

#### Scenario: Pausing keeps a pending placement
- **WHEN** a house from the tray is pending, and the game is paused and resumed
- **THEN** the house is still pending on its tile, and confirming it brings the tray back

### Requirement: Tool strip over the build tray
On iPhone the tool strip SHALL hide while the build tray is open, because the tray shows the armed building, its price and what is missing. While the First steps guide shows, the strip SHALL stay above the tray in portrait and beside it in landscape, so that a new player still reads the hint and the guide's warnings.

#### Scenario: The guide keeps the strip
- **WHEN** the First steps guide shows, the player owns no farm and picks the house from the tray
- **THEN** the strip shows its hint with "No farm yet: residents need food"

#### Scenario: No strip once the guide is gone
- **WHEN** the player has hidden the guide and picks the house from the tray
- **THEN** no tool strip shows while the tray is open

### Requirement: The build tray leaves room for banners
An open build tray on iPhone MUST NOT hide a session banner. The banner SHALL sit above the tray in portrait and beside it in landscape, clear of the tray's tiles. The deficit hint holds the game until the player answers it, so its Resume button SHALL be reachable while the tray is open.

#### Scenario: The deficit hint shows over an open tray
- **WHEN** the tray is open on a 667 by 375 or 375 by 667 point phone and the treasury falls below zero for the first time
- **THEN** the deficit hint shows, and neither it nor its Resume button overlaps the tray

### Requirement: iPhone panels slide from the bar
On iPhone the tray, the stocks panel, the pause strip, the docked callout and the placement bar SHALL slide in from the bar's side and fade, with the shared 0.3 second panel spring. With Reduce Motion on they SHALL only fade, in 0.15 seconds.

#### Scenario: Phone panels use the panel motion
- **WHEN** the motion of the build tray is read with Reduce Motion off and on
- **THEN** it slides from the bottom edge in portrait and the leading edge in landscape, and with Reduce Motion it fades in 0.15 seconds without moving

### Requirement: iPhone HUD target sizes
Every control of the iPhone HUD outside the arrows around a ghost SHALL have a target of at least 44 by 44 points, at least 8 points from the next control's target and at least 4 points from the screen's edge, inside the safe area. This SHALL hold at every size from 375 by 667 to 440 by 956 points, in both orientations.

#### Scenario: Targets on the smallest phone
- **WHEN** the resting, choosing and paused layouts are made for 375 by 667 and 667 by 375 points
- **THEN** every control's target is at least 44 by 44 points, 8 points from the next and 4 points from the edge

### Requirement: Dragging a pending building
On iPhone, a one-finger drag that starts on the pending building's plot, or within 22 points of the plot's middle, SHALL move the building tile by tile under the finger and SHALL NOT pan the map. The building SHALL keep its distance to the finger from the start of the drag and SHALL stop at the map's edge. The map SHALL hold still until the finger lifts. Lifting the finger MUST NOT build. A drag that starts anywhere else SHALL pan.

#### Scenario: A drag on the outline moves it
- **WHEN** a house is pending at (3, 4) and the player drags it by two tiles along x
- **THEN** the house is pending at (5, 4), the camera has not moved and no command is enqueued

#### Scenario: A drag beside the outline pans
- **WHEN** a house is pending and the player drags from a tile five tiles away
- **THEN** the camera moves and the house stays pending on its tile

### Requirement: A drag from an arrow pans
On iPhone, a one-finger drag that starts on a placement arrow, or within 12 points of one, and leaves the 10 point tap distance SHALL pan the map and MUST NOT nudge the building. The map SHALL follow the finger even though the arrow moves with the map.

#### Scenario: Dragging from an arrow
- **WHEN** the player puts a finger on an arrow, drags it by 60 points and lifts it
- **THEN** the map has moved with the finger and the building stays pending on its tile

#### Scenario: A short wobble still nudges
- **WHEN** the player taps an arrow and the finger moves by 5 points
- **THEN** the building moves by one tile

### Requirement: The map follows a nudged building
On iPhone, when an arrow moves the pending building's plot past the area below the top bar, inside the safe area and clear of the placement bar, the map SHALL move by the shortest distance that brings the plot back into that area, in 0.3 seconds, or at once with Reduce Motion. The arrows SHALL stay under the finger as in `rendering-2_5d` / Placement HUD.

#### Scenario: Nudging toward the edge of the screen
- **WHEN** the player taps one arrow until the plot would leave the screen, on any side
- **THEN** the plot is fully visible after each tap and every tap moves the building by one tile

### Requirement: Confirming a building out of view shows it first
On iPhone, when a pan has left the pending building hidden, the first tap on the confirm button SHALL move the map until the plot is visible and MUST NOT build. The next tap SHALL confirm as usual. VoiceOver's Place action SHALL confirm at once. Hidden means the middle of the plot is outside that area or behind the bar: while the middle shows, the first tap builds.

#### Scenario: The first check brings the building back
- **WHEN** the player pans until the pending house lies behind the bar or off the screen and taps confirm
- **THEN** the house is visible above the bar, still pending, and no command is enqueued

#### Scenario: The second check builds
- **WHEN** the house has come back into view and the player taps confirm again
- **THEN** the house is enqueued

### Requirement: Changing the building while placing
On iPhone, tapping the building's picture in the placement bar SHALL open the build tray and keep the ghost on its tile. Picking another kind SHALL put that kind's ghost on the same tile and return to the placement bar. Closing the tray without a pick SHALL return to the placement bar with the ghost unchanged. A tap on the map while the tray is open SHALL move the ghost and bring the placement bar back. A tray that was closed before the picture was tapped SHALL be closed again when the player returns without a pick. While the tray is open, the nudge arrows SHALL be hidden. When the placement bar returns, the map SHALL bring a hidden building into view, also one the player had panned away. None of this SHALL enqueue a command.

#### Scenario: Another kind takes the ghost's tile
- **WHEN** a house is pending at (3, 4) and the player picks the farm from the reopened tray
- **THEN** a farm is pending at (3, 4), the farm tool is armed and no command is enqueued

#### Scenario: Closing the tray keeps the ghost
- **WHEN** a house is pending, and the player opens the tray from the placement bar and closes it
- **THEN** the house is still pending on its tile

#### Scenario: A hidden building comes into view with the bar
- **WHEN** the player pans a pending house off the screen while the tray is open and then picks a farm
- **THEN** the farm is visible above the bar, still pending, and no command is enqueued

#### Scenario: A map tap returns to the bar
- **WHEN** a house is pending, and the player opens the tray from the placement bar and taps another tile
- **THEN** the house is pending on that tile and the placement bar is back

#### Scenario: A placement from the tile menu leaves no tray behind
- **WHEN** a house placed from the tile menu is pending, and the player opens the tray from the bar and closes it
- **THEN** the house is still pending, and no tray is open

### Requirement: Swapped thumb bar items ignore early taps
When the thumb bar changes between its resting and its building items, the items that changed SHALL ignore taps for 0.35 seconds, as the placement bar does, so a double tap on Build cannot reach the button that takes its place. VoiceOver activations SHALL NOT be held back.

#### Scenario: A double tap on Build does nothing more
- **WHEN** the player taps Build twice within 0.3 seconds
- **THEN** the tray is open and stays open

### Requirement: Thumb bar on iPhone
On iPhone one bar SHALL hold six controls: Build, Demolish, Road, Stocks, Pause and Speed. In portrait it SHALL sit at the bottom, 62 points tall, with a label under each icon; in landscape it SHALL be the left rail, 56 points wide, without labels. While the build tray is open the first four SHALL be Done, Town, Gather and Craft. Pause and Speed MUST keep their places in both. Demolish SHALL stand where Town stands while building, so that Demolish takes the place of the one category the tray opens at, which needs no tap to reach. The bar SHALL hide in route mode.

#### Scenario: The bar at rest
- **WHEN** the thumb bar's items are read with no tray open
- **THEN** they are Build, Demolish, Road, Stocks, Pause and Speed

#### Scenario: The bar while building
- **WHEN** the player taps Build
- **THEN** the tray opens at the Town tiles, the items are Done, Town, Gather, Craft, Pause and Speed, and Pause and Speed have not moved

#### Scenario: Gather and Craft do not turn into Demolish
- **WHEN** the tray is closed after the player chose from Gather or Craft
- **THEN** Road and Stocks stand where Gather and Craft did, and Demolish where Town did

#### Scenario: Done returns to rest
- **WHEN** the player taps Done with the house tool armed
- **THEN** the tray is closed, no tool is armed and the bar shows its resting items

### Requirement: Category buttons under Done
While the thumb bar shows Done, a category button SHALL only scroll the tray to its tiles; tapping the highlighted category SHALL leave the tray open, at its first tile. Done SHALL be the button that closes the tray.

#### Scenario: The highlighted category keeps the tray
- **WHEN** the thumb bar shows Done, Town is highlighted and the player taps Town
- **THEN** the tray stays open at the first Town tile

### Requirement: Road and Demolish on the thumb bar
Tapping Road or Demolish on the thumb bar SHALL arm that tool, highlight the button and show the tool strip above the bar. Tapping the highlighted button SHALL drop the tool and hide the strip.

#### Scenario: Road toggles
- **WHEN** the player taps Road twice
- **THEN** the road tool is armed after the first tap and no tool is armed after the second

### Requirement: Top row on iPhone
On iPhone the status pill SHALL be a row 44 points tall that shows money, population, the island's name and the date. It has no controls but one: in portrait, while "Ships & islands" is offered, the island's name is a button the height of the row that opens that list. When the row is too narrow, the island's name SHALL shorten first and money SHALL never shorten. From the `accessibility1` text size the date SHALL hide from the row but stay in its VoiceOver label.

#### Scenario: The top row holds no controls
- **WHEN** the top row is laid out on a phone whose player has nothing to list in "Ships & islands"
- **THEN** it shows money, population, island and date, and nothing in it is a button

#### Scenario: The island's name opens the list
- **WHEN** a phone in portrait offers "Ships & islands" and the top row names an island
- **THEN** the name is a button that opens the list, and More has no entry for it

#### Scenario: Money keeps its digits
- **WHEN** the treasury holds $999,085 on a phone 375 points wide
- **THEN** the money reads "$999,085" and the island's name gives way

#### Scenario: Large text hides the date
- **WHEN** the text size is accessibility 1
- **THEN** the row shows no date and its VoiceOver label still names the date

### Requirement: Menus that do not fit fold into More
On an iPhone in landscape the menu buttons SHALL be 44 by 44 points and stay in one row beside the top row. When they do not all fit, the row SHALL keep the leading ones in their order and end with a More button whose menu lists the rest in the same order.

#### Scenario: Too many menus for a short phone
- **WHEN** seven menu buttons are laid out on a 667 by 375 point phone and five fit
- **THEN** the row shows the first four and More, and More lists the last three

#### Scenario: Enough room shows every menu
- **WHEN** every menu button fits
- **THEN** the row shows all of them and no More button

### Requirement: Stocks panel on iPhone
On iPhone the Stocks button SHALL open the island's goods in a panel: above the thumb bar in portrait, and 372 points wide at the bottom right in landscape. It SHALL show the goods in three columns, each with its icon, name and count. A close button in the panel or a second tap on Stocks SHALL close it. On a rival's island the button SHALL be disabled.

#### Scenario: Stocks open with one tap
- **WHEN** the camera is on an island holding 12 wood and the player taps Stocks
- **THEN** the panel lists wood 12, and a second tap closes it

#### Scenario: No stocks for a rival
- **WHEN** the camera is on a rival's island
- **THEN** the Stocks button is disabled and no panel is open

### Requirement: The stocks panel shows what matters first
The iPhone stocks panel SHALL first list only the goods the island holds, the goods a tier living there needs, and the inputs of the player's buildings there. A listed good with a count of 0 SHALL be marked "short". "All goods (N)" SHALL show every good the island holds or can store, and every good marked "short", N being their number, and "Only what matters" SHALL return to the short list.

#### Scenario: A needed good that ran out is marked
- **WHEN** peasants live on an island with no food
- **THEN** the short list shows food with 0, marked short

#### Scenario: An unneeded good stays out
- **WHEN** the island can store wine, holds none, and nobody and nothing there uses it
- **THEN** wine is missing from the short list and present under All goods

### Requirement: One panel at a time on iPhone
On iPhone the build tray, the stocks panel, the inspector callout and the strip of Road and Demolish SHALL share one place, and opening one SHALL close the others. The guide's strip over the tray is no panel. Opening the tray SHALL clear the selection. Opening the stocks SHALL clear the selection and drop the tool. Selecting a tile SHALL close the tray and the stocks. A selection with no callout, as of empty ground, SHALL NOT count as an open panel. The pause strip SHALL show there only while the place is otherwise empty.

#### Scenario: Stocks close the tray
- **WHEN** the tray is open with the house tool armed and the player opens the stocks
- **THEN** only the stocks panel is open and no tool is armed

#### Scenario: A selection closes the stocks
- **WHEN** the stocks panel is open and the player taps a building
- **THEN** the callout is the only open panel

#### Scenario: Empty ground is no panel
- **WHEN** a note waits behind a building's callout and the player taps empty ground
- **THEN** no panel is open and the note shows

### Requirement: First steps and orders yield to iPhone panels
On iPhone, opening a panel at the bottom or starting a placement SHALL collapse an expanded First steps card and close the order board. Expanding the card or opening the board SHALL close the open panel. The First steps capsule SHALL sit under the top row with a target 44 points tall.

#### Scenario: Building collapses the card
- **WHEN** the First steps card is expanded and the player taps Build
- **THEN** the card is collapsed and the tray is open

#### Scenario: The card closes the tray
- **WHEN** the tray is open and the player expands the First steps card
- **THEN** the tray is closed and the card is expanded

### Requirement: The coach mark waits for the First steps card
While the First steps card is opened from its capsule, the touch coach mark SHALL be hidden. It MUST NOT count as dismissed, and SHALL show again once the card closes.

#### Scenario: The coach mark comes back
- **WHEN** the coach mark shows on an iPhone and the player opens the First steps card and closes it again
- **THEN** the coach mark is hidden while the card is open and shows again after, with the stored flag unset

### Requirement: The corner minimap yields on iPhone
On an iPhone in landscape, the corner minimap SHALL hide while the placement bar, the stocks panel or the pause strip sits at the bottom right, and SHALL come back when it goes. The player's choice to show the minimap MUST NOT change.

#### Scenario: The minimap returns
- **WHEN** the minimap shows in landscape and the player opens and closes the stocks
- **THEN** the minimap is hidden while the stocks are open and shown again after

### Requirement: Banners wait while a building is placed
On iPhone a timed banner SHALL NOT show while a placement is pending. A banner on screen when the placement starts SHALL go back to the front of the queue. Waiting banners SHALL show in their order once the placement ends. The deficit hint and the game-over banner SHALL show at once. A banner that goes stale, such as an order offer's, SHALL NOT wait, so that it is not told late or lost.

#### Scenario: A banner waits for the placement
- **WHEN** a house is pending on a phone and a history event raises its banner
- **THEN** no banner shows until the placement is confirmed or cancelled, and then the banner shows

#### Scenario: An offer's banner does not wait
- **WHEN** a house is pending on a phone and an order is offered
- **THEN** the offer's banner shows

#### Scenario: The deficit hint does not wait
- **WHEN** a house is pending on a phone and the treasury falls below zero for the first time
- **THEN** the deficit hint shows at once

### Requirement: Pausing on iPhone keeps the town in view
On iPhone the pause button SHALL stop time without a sheet. While paused, a filled Resume button SHALL take the place of Pause, and a strip above the thumb bar SHALL read "Game Paused" and "You can still build." with a Menu button. While paused and placing, a "Paused" tag SHALL show under the top row. The placement bar covers Pause and Resume until the player confirms or cancels.

#### Scenario: A placement hides Resume, not the pause
- **WHEN** the game is paused on a phone, and the player picks a tile for a house and cancels it
- **THEN** the "Paused" tag shows while the house is pending, and afterwards the game is still paused with Resume in the bar

#### Scenario: Pause shows the strip
- **WHEN** the player taps Pause on a phone
- **THEN** the game is paused, the strip shows and no sheet is open

#### Scenario: Resume from the bar
- **WHEN** the game is paused on a phone and the player taps Resume
- **THEN** time runs and the strip is gone

#### Scenario: The pause sheet stays elsewhere
- **WHEN** the player taps pause on an iPad
- **THEN** the pause menu opens as a sheet

### Requirement: The pause menu opens from the strip
On iPhone the pause menu SHALL open only from the strip's Menu button. Closing the menu SHALL leave the game paused; its Resume SHALL resume the game. Settings opened from the menu SHALL return to it.

#### Scenario: Closing the menu stays paused
- **WHEN** the player opens the menu from the strip and swipes it away
- **THEN** the game is still paused and the strip shows

#### Scenario: Settings return to the menu
- **WHEN** the player opens Settings from the menu on a phone and closes them
- **THEN** the pause menu shows again

### Requirement: Building while paused
While the game is paused on iPhone, the build tray, placing, roads, Demolish, the stocks and the callout SHALL work as they do while time runs. Each command SHALL take effect at once: its building or road appears, and money and materials are deducted. Time MUST NOT advance, so no building work, production or tax happens until the game resumes.

#### Scenario: A house placed while paused appears
- **WHEN** the game is paused on a phone and the player confirms a house
- **THEN** the house stands as a building site, its price is deducted and the date has not changed

#### Scenario: Building work waits for the resume
- **WHEN** a building site is placed while paused and one minute passes
- **THEN** its building work has not started, and it starts once the game resumes

### Requirement: Docked callout on iPhone
In portrait on iPhone the inspector callout SHALL dock above the thumb bar. It SHALL show the building's picture, name, tier, lines and need chips, and its buttons: Details for a house or a port, and Demolish. The market opens as in the change `open-market-sheet`. It SHALL take at most 60 percent of the screen's height; its content SHALL scroll and its buttons stay visible. A tap on empty ground or a VoiceOver escape SHALL close it.

#### Scenario: A house docks above the bar
- **WHEN** the player selects a house on a phone in portrait
- **THEN** the callout sits 8 points above the thumb bar with Details and Demolish, and points at no tile

#### Scenario: Details keep the buttons on screen
- **WHEN** the player opens Details on a 375 by 667 point phone
- **THEN** the callout is at most 400 points tall and its three buttons are visible

### Requirement: The docked callout keeps its building in view
When the docked callout would cover the selected building, the map SHALL move by the shortest distance that puts the building between the top row and the callout, in 0.3 seconds with an ease-out. With Reduce Motion on it SHALL jump. Closing the callout MUST NOT move the map.

#### Scenario: A low building moves into view
- **WHEN** the player selects a house that the docked callout would cover
- **THEN** the map moves until the house is above the callout

#### Scenario: A building in view leaves the map alone
- **WHEN** the player selects a house above the docked callout's place
- **THEN** the map does not move
