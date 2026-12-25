## MODIFIED Requirements

### Requirement: Inspector callout beside the building

Selecting a building SHALL show the inspector as a callout next to it: 14 points right of the building's edge when the build controls are in the rail, 12 points below it when they are in the dock. When that side has no room the callout MUST flip to the other side, and it MUST stay inside the area the status pill, menus, rail and dock leave free. It MUST also stay clear of the open stocks tray and a session banner wherever a part of that area below, above or beside them holds it; where none does, as with tray and banner together on a short landscape phone, they draw over it. In a free area under 260 points tall the header scrolls with the details, so the footer stays on screen. While the callout stays open on the same building, with the same camera, screen size and Details state, lines that come and go, such as a warning, MUST grow and shrink it above its footer, so its buttons don't move. A house's or producer's callout that shows no warning yet SHALL open at least 90 points under the free area's top where it still fits there, so it has that room to grow. This room MUST NOT move a callout that stands above its building down from its place; where that leaves less room than a warning needs, the buttons move by what is missing. The callout SHALL show the building's name with a house's tier beside it, a residents meter for a house, and its key lines: residents for a house, its needs shown as chips instead of a line (see "Callout shows goods as icons"), then, below its top tier, "Next: <tier> need <goods>" naming the goods the next tier needs that its own tier does not, otherwise the lines of "A card shows what the player can use", followed by the building's issue when it has one, shown with a warning symbol. Details SHALL show for a house and a port only, holds their other lines and controls, and stays open for the session once chosen. A button in the callout that is off SHALL be drawn clearly lighter than one that works, its text still readable on the paper. On iOS and iPadOS, Details, Actions and Demolish SHALL take taps, and give VoiceOver a frame, at least 44 points wide and tall, without changing how the callout looks and without one covering another's. A Demolish that demolishes without asking (see "Demolish asks first") MUST take no tap outside the card; in two rows it is then as tall as the card's padding and the gap between the rows allow, about 30 points. The callout SHALL offer Demolish for the player's buildings, which demolishes the selected tile as in "Demolish asks first" and clears the selection once the demolish command is enqueued.

#### Scenario: A button that is off is faded
- **WHEN** the treasury can't pay for "Clear ruins" or "Commission art"
- **THEN** the button is drawn lighter than it is while it works

#### Scenario: A callout button has a 44 point target
- **WHEN** the callout's footer is in one row, or in two, and Demolish asks first
- **THEN** Details, Actions and Demolish each take taps in an area of at least 44 by 44 points, and no two areas overlap

#### Scenario: A Demolish that does not ask stays inside the card
- **WHEN** the callout shows a road, ruins or a burning building
- **THEN** Demolish takes no tap outside the card, in an area 44 points tall in one row and about 30 in two

#### Scenario: A warning does not move the callout's buttons
- **WHEN** a house's callout is open beside or below its building, or above it with room to grow, and its shortage warning appears, goes and appears again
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
- **THEN** its only line is "Trees in reach: 9" when 9 trees are in reach

#### Scenario: Callout names what stops a building
- **WHEN** the player selects a farm with no road beside it
- **THEN** the inspector's problem is "No road: connect it to a road" and it shows with the warning symbol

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
- **WHEN** the stocks tray is open and the player selects a building
- **THEN** the callout does not overlap the tray

#### Scenario: A map tap closes the town market
- **WHEN** the market is open beside the map and the player taps the map
- **THEN** the market is closed, the tapped tile is selected and no command is enqueued

#### Scenario: Demolish from the callout
- **WHEN** the player selects their house, taps Demolish in the callout and confirms
- **THEN** a demolish command for the house's tile is enqueued and nothing is selected

#### Scenario: Callout names the next tier's needs

- **WHEN** the player selects a citizens' house in a Northern European town, then a peasants' house, then a merchants' house
- **THEN** the first two have the key lines "Next: Merchants need bread, tools, beer" and "Next: Citizens need planks", and the merchants' house has no "Next:" line

### Requirement: Rival market in the inspector

The inspector on a rival port SHALL show a Market section with a "Sells" and a "Buys" list. Each row SHALL show the good's icon and name, "<quantity> available" or "wants <quantity>" under the name, and the price at the right edge. The rows SHALL have no buttons. An empty list SHALL read "Nothing for sale" or "Buying nothing".

#### Scenario: Market rows

- **WHEN** the player inspects a rival port whose island holds 42 wood and no tools
- **THEN** the Sells list has a row "Wood" with "12 available" and $5, and the Buys list has a row "Tools" with "wants 20" and $22

### Requirement: Signature inspector

The inspector SHALL show, for a monument, its stage out of 25 or "Complete: taxes +10%"; for a guild hall, how many workshops it speeds up; for a gallery, a "Commission art ($200)" button, disabled while a commission runs or the balance is below $200, and the time left of a running commission; for a steam engine and a power plant, how many workshops and houses it affects, or "Out of <fuel>" without fuel. A house's inspector SHALL note when it is smoky, energised or inspired.

#### Scenario: Commission button

- **WHEN** the player selects a gallery with no commission and a balance of $500, and taps "Commission art ($200)"
- **THEN** a commission command for that gallery is enqueued, and the button is disabled once the commission runs

#### Scenario: Fuel shows only when it is missing

- **WHEN** the player selects a steam engine with charcoal, and then one without
- **THEN** the first card names what the engine speeds up and does not say "Fuelled", and the second reads "Out of charcoal"

#### Scenario: Smoky house note

- **WHEN** the player selects a smoky merchant house
- **THEN** the inspector shows "Smoky: −2 residents"

### Requirement: The inspector warns of a house about to decline

For a house with a `.runningShort(good, intervals:, grace:)` issue, the inspector's "Problem:" line SHALL read "Short of <good>: residents will leave" during the grace and "Short of <good>: residents are leaving" once the intervals have reached the grace. The text MUST NOT carry a count, so the building-problem banner names it once, not at every interval. During the grace, Details SHALL list "Residents leave in <time>", the time in minutes and seconds at normal speed until the grace ends. After the grace there is no such line.

#### Scenario: Problem text names the coming decline
- **WHEN** the inspector describes `.runningShort(.tools, intervals: 1, grace: 3)` and `.runningShort(.tools, intervals: 3, grace: 3)`
- **THEN** they read "Short of tools: residents will leave" and "Short of tools: residents are leaving"

#### Scenario: Details never counts past the grace
- **WHEN** the player selects a merchant house short of tools for 5 intervals with a grace of 3
- **THEN** its details name no time

#### Scenario: Details counts the intervals
- **WHEN** the player selects a merchant house short of tools for 1 of its 3 intervals, 50 ticks after the last one
- **THEN** its details contain "Residents leave in 0:15"

### Requirement: Inspector uses culture tier names

The inspector SHALL name a house's tier with the world culture's name for it.

#### Scenario: Mediterranean inspector

- **WHEN** the inspector shows a peasants-tier house in a Mediterranean world
- **THEN** the tag beside its name reads "Plebeians"

### Requirement: Town center market panel

A player's operational town center SHALL have a market, opened by the Market button on its card. The market SHALL list every good it sells (a non-zero buy limit) and every good with a non-zero limit that the island holds or produces or that the player traded this season. The other goods with a non-zero limit SHALL be collapsed under an "Other goods (N)" row, which shows them, in catalog order, when chosen. Each row SHALL show the good's icon, its name, "You have <n>" or "You have none", and the price to buy and to sell for one unit, with a dash for a side the market does not trade. A rival's town center SHALL have no market.

#### Scenario: Town market rows
- **WHEN** the player opens the market at the start of a season with 24 wood and 30 tools
- **THEN** wood's row reads "You have 24", $6 and $2, and the tools row reads "You have 30", a dash and $15

#### Scenario: Goods the island cannot use are collapsed
- **WHEN** the player opens their market in a new Northern European game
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
- **WHEN** the player opens wood, chooses 5 and taps Buy
- **THEN** a `marketBuy` command for that town center, wood and 5 is enqueued

#### Scenario: Buy disabled at the limit
- **WHEN** the player has bought 10 wood this season
- **THEN** wood's Buy button is disabled for every amount

#### Scenario: Buy enabled while a warehouse has room
- **WHEN** the player's town center is full and a warehouse on its island has room
- **THEN** wood's Buy button is enabled

#### Scenario: Sell disabled without stock
- **WHEN** the player's island holds no iron
- **THEN** iron's Sell button is disabled for every amount

#### Scenario: Market locked after game over
- **WHEN** the game is over and the player selects their town center
- **THEN** its Market button is disabled, so nothing can be traded

#### Scenario: No market at a rival town center
- **WHEN** the player selects a rival's town center
- **THEN** its card has no Market button

### Requirement: HUD chrome caps Dynamic Type
The HUD's chrome (the status pill, the More and menu buttons, the First steps capsule, the coachmark, the build bar and its drawer tiles, the tool strip, the session banner, the date chip and the building card) SHALL stop growing at the `accessibility1` text size. Icon buttons SHALL NOT scale with the text. One-line labels SHALL shrink and then truncate rather than wrap, and a word MUST NOT break across lines. Sheets and panels SHALL keep scaling with the text.

#### Scenario: Chrome stays on screen at the largest text
- **WHEN** the text size is accessibility 5 on an iPhone in portrait
- **THEN** the More button, the First steps capsule and the coachmark keep their `accessibility1` size, and no word in them breaks

#### Scenario: The building card stays on screen at the largest text
- **WHEN** the text size is accessibility 5 on an iPhone 375 by 667 or 402 by 874 points in portrait, and a house or a lumberjack is selected
- **THEN** the card keeps its `accessibility1` size, and Details, Actions and Demolish are on screen

## ADDED Requirements

### Requirement: A card shows what the player can use
A building's card MUST NOT show its kind, anchor, footprint, state, build ticks or a connected road, and MUST NOT count in ticks or intervals. Every line it has SHALL be up front, except for a house and a port, which keep Details.

#### Scenario: Nothing is wrong, so nothing is said
- **WHEN** the player selects a working warehouse on a road
- **THEN** its card shows its picture, its name, its lines about the houses it serves if it has any, Actions and Demolish, and no Details button

#### Scenario: A road keeps its card
- **WHEN** the player selects a road tile
- **THEN** its card shows with its name, Actions and Demolish and no line

#### Scenario: A town center speaks plainly
- **WHEN** the player selects a town center that serves 5 houses with 1 of 2 porters out
- **THEN** its lines read "Supplies 5 houses, up to 18 road tiles away" and "Porters: 1 of 2 out", not in monospaced type

#### Scenario: A physician names seconds
- **WHEN** the player selects a physician
- **THEN** its card names the houses it keeps safe and reads "Burns 1 herb every 10 seconds, only while a fever is warned or under way"

#### Scenario: Controls are up front
- **WHEN** the player selects a gallery or a caravanserai
- **THEN** "Commission art" or the export picker shows without a further tap

### Requirement: A building site shows a progress bar
The card of a building that is planned or being built SHALL show a bar filled by the share of its building work that is done, and no count of ticks. VoiceOver SHALL read it as "Being built, <n> percent".

#### Scenario: A site at a fifth
- **WHEN** the player selects a house with 4 of its 20 ticks of building work done
- **THEN** the bar is one fifth full and VoiceOver reads "Being built, 20 percent"

### Requirement: Market button on the town center's card
The card of the player's town center SHALL have a green Market button at least 44 points tall, and no Details button. While the citizens ask for a luxury, the button SHALL show that good's icon and "Your <citizens> want <good>". After the game is over it SHALL be disabled and say so.

#### Scenario: The button names the wish
- **WHEN** a Northern European house asked for beer and the player selects the town center
- **THEN** the button reads "Market" and "Your citizens want beer"

#### Scenario: Game over locks the market
- **WHEN** the game is over and the player selects their town center
- **THEN** the Market button is disabled and reads "The game is over"

### Requirement: The market opens on the wanted good
When the citizens ask for a luxury, the market SHALL open with that good first and open, under the heading "Your <citizens> want <good>". Without a wish, the good of a regular delivery at this town center SHALL come first, closed. All other goods SHALL follow in catalog order. The order MUST NOT change while the market is open.

#### Scenario: Beer is first and open
- **WHEN** the citizens want beer and the player opens the market
- **THEN** beer is the first row and open, with the regular delivery under it, and wood is the second

#### Scenario: No wish, nothing open
- **WHEN** the player of a single-island game opens the market
- **THEN** wood is the first row, no good is open and there is no heading

#### Scenario: Rows stay in place
- **WHEN** the wish is met while the market is open
- **THEN** the heading goes, and beer stays the first row until the market closes

### Requirement: Opening a good does not trade
A tap on a good's row SHALL open it and close the one open before, or close it when it was open. It MUST NOT trade. An open good SHALL show the amounts 1, 5 and Max., one Buy and one Sell button, and what is left this season.

#### Scenario: A tap on a row
- **WHEN** beer is open and the player taps wood
- **THEN** wood is open, beer is closed and no command is enqueued

#### Scenario: What is left this season
- **WHEN** the player opens wood, then bread, which the market only buys
- **THEN** wood reads "This season: 10 left to buy, 20 to sell" and bread "This season: 20 left to sell"

### Requirement: The market remembers the amount
"Max." SHALL be chosen first for the good the citizens want, and 1 for every other good. While the market is open it SHALL remember the choice for each good. Closing it SHALL forget them.

#### Scenario: A choice per good
- **WHEN** the player chooses 5 for wood, opens planks and opens wood again
- **THEN** wood has 5 chosen, planks had 1, and after closing and opening the market wood has 1

### Requirement: A trade button says what it does
A Buy or Sell button SHALL name the amount it will trade and the money it costs or brings, and SHALL enqueue exactly that amount. The amount SHALL be the chosen one, or less when the season's limit, the money, the room or the stock allows less.

#### Scenario: Max. for beer
- **WHEN** 3 beer are left this season at $32 and the player has $1,000 and room
- **THEN** the button reads "Buy 3" and "$96", and a tap enqueues a `marketBuy` command for that town center, beer and 3

#### Scenario: Fewer than chosen
- **WHEN** 5 is chosen for wood at $6 and the player has $20
- **THEN** the button reads "Buy 3" and "$18"

### Requirement: A grey trade button says why
A button that can trade nothing SHALL be disabled and show the reason in place of the amount. For Buy it SHALL be the first that applies of: not sold here, sold out this season, the stores are full, not enough money. For Sell: not wanted here, nothing in stock, no more wanted this season.

#### Scenario: Reasons to buy nothing
- **WHEN** the season's beer is sold out, wood has no room, and planks cost more than the player has
- **THEN** their Buy buttons are disabled and read "Sold out this season", "Your stores are full" and "Not enough money"

#### Scenario: Reasons to sell nothing
- **WHEN** the island holds no iron, and the player has sold all the tools the market takes this season
- **THEN** their Sell buttons are disabled and read "None to sell" and "No more wanted this season"

#### Scenario: A good the market only buys
- **WHEN** the player opens bread
- **THEN** its Buy button is disabled and reads "Not sold here"

### Requirement: The open market follows the game
The game SHALL go on while the market is open, and prices, amounts, stock, money and what is left SHALL follow it without moving a row or a button. Only the visit's open good and amounts stay as the player left them.

#### Scenario: A new season
- **WHEN** beer is sold out, "Max." is chosen and a new season begins while the market is open
- **THEN** the button reads "Buy 3" and "$96" again and has not moved

#### Scenario: A trade shows
- **WHEN** the player buys 3 beer and one tick runs
- **THEN** beer reads "You have 3", its Buy button "Sold out this season" and the money is $96 less

### Requirement: The market sheet on iPhone
On iPhone the market SHALL open as a parchment sheet over the full width, with its title, the money and Done always visible while the rows scroll. Every target SHALL be at least 44 by 44 points. At the largest text size texts SHALL wrap and the rows grow; nothing is cut off or scaled down.

#### Scenario: Targets on the smallest phone
- **WHEN** the market is open on a 375 by 667 point phone in German
- **THEN** each row, each amount, Buy, Sell, the delivery, Other goods and Done takes taps in at least 44 by 44 points

#### Scenario: Largest text
- **WHEN** the text size is the largest one
- **THEN** Buy and Sell stand one under the other, and every text is complete

### Requirement: Messages while the market sheet is open
While the market sheet is open, a banner SHALL wait and show after it closes, unless it has lapsed. An urgent banner SHALL show at the bottom of the sheet for its usual time and MUST NOT move the rows above it.

#### Scenario: An order offer waits
- **WHEN** an order is offered while the sheet is open and the player closes the sheet before the offer lapses
- **THEN** its banner shows then

#### Scenario: Fire shows at once
- **WHEN** a house catches fire while the sheet is open
- **THEN** "Fire!" shows at the bottom of the sheet, and the open good's buttons have not moved

### Requirement: What closes the market
The market SHALL close with Done, and before anything that stops the game shows: a deficit or backup card, a chapter card, the win sheet, the pause menu and the end of the game. It SHALL also close when its town center is no longer a working town center of the player. Closing it MUST NOT enqueue a command.

#### Scenario: Bankrupt while trading
- **WHEN** the game ends while the market is open
- **THEN** the market closes, the "Bankrupt" banner shows and nothing can be traded

#### Scenario: A deficit card
- **WHEN** the deficit card stops the game while the market is open
- **THEN** the market closes and the card with its Resume button is visible

### Requirement: The market panel on iPad and Mac
On iPad and Mac the market SHALL replace the town center's card with a panel 350 points wide that stays inside the area the bars leave free and scrolls when it is taller. Done and Esc SHALL return to the card. A tap on the map SHALL close the market and then select as any map tap does. Arming a build tool or starting a route SHALL close it, as both hide the card. At accessibility text sizes the panel SHALL open at the top of the free area. The panel's top edge MUST NOT move while it is open. An iPad window too narrow for the panel uses the iPhone layout, and so its sheet.

#### Scenario: Esc steps back once
- **WHEN** the market is open on the Mac and the player presses Esc twice
- **THEN** the first press shows the card and the second closes it

#### Scenario: A tap on a house beside the panel
- **WHEN** the market is open on an iPad and the player taps a house
- **THEN** the market is closed, the house is selected and no command is enqueued

#### Scenario: A narrow iPad window
- **WHEN** an iPad window is 320 points wide and the player presses Market
- **THEN** the market opens as the iPhone's sheet and no text is cut off

### Requirement: The market on Apple TV
On Apple TV the market SHALL open as a panel 820 points wide at the right edge of the free area, over a dimmed map. The focus SHALL start on the wanted good's Buy button, or on the first row when nothing is open or Buy is disabled. The remote SHALL reach Done, every row, every amount, every enabled button, the delivery and Other goods, and the list SHALL scroll with it. Back SHALL return to the card with the focus on Market. Play/Pause SHALL close the market and return to the map.

#### Scenario: Focus starts on Buy
- **WHEN** the citizens want beer and the player presses Market
- **THEN** "Buy 3" has the focus

#### Scenario: The remote reaches the last row
- **WHEN** the player presses down from the first row until the focus stops moving
- **THEN** every row had the focus once, in order, and Other goods has it last

#### Scenario: Back returns to the card
- **WHEN** the player presses Back in the market
- **THEN** the card shows with the focus on Market and the game is not paused

#### Scenario: Play/Pause goes back to the map
- **WHEN** the market is open and the player presses Play/Pause
- **THEN** the market is closed and the remote moves over the map, which is no longer dimmed
