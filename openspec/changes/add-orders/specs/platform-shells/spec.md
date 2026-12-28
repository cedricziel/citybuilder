## ADDED Requirements

### Requirement: Order board

A game with an active calendar SHALL offer an Orders screen (the order board) from the HUD, on iPhone, iPad, Mac and Apple TV. The board SHALL list the open orders, accepted first and then offers by deadline, as cards. A card's status line SHALL read "Offer ends with <season>" for an offer, reading "With your own ship to <town>. Offer ends with <season>" when a rival asks, "In stores X of Q" for an accepted crown order with nothing sent (with ", too late to send" when a shipment could no longer arrive in time, and "No town center to send to" without a town center), "Delivered X of Q, Y on the road" once goods are sent, and "Delivered X of Q by ship" for a rival's, with the lines about the player's own ship below it (`explain-winter-and-ship-orders`). Each card SHALL show the issuer, the title, the good and quantity, the deadline as a date, the reward and the favour at stake. A card whose order costs favour when missed SHALL say how much while the order is open, on a line of its own except in the landscape phone's short form below. An offer SHALL show Accept and Decline. An accepted crown order SHALL show how much of the good the stores hold against the quantity and a Send button, enabled only when the plan exists; an accepted rival order SHALL show the units delivered. An accepted order that has nothing sent SHALL show Abandon, which SHALL ask in an alert that names the order and the favour it costs, and give up the order only when the player confirms. A board without cards SHALL say "No orders yet" before the first season orders are issued in, and from then on the season in which the crown may next ask. Accept SHALL be disabled with 2 orders accepted. The board SHALL show the favour of the crown and of each rival with its step and its perk, and every control SHALL be disabled after the game is over. On a phone in landscape the card SHALL leave out the title, which VoiceOver SHALL still read ahead of the buttons, and the order board layout below says what else differs there. The look comes from the approved canvas.

#### Scenario: Board lists accepted orders first

- **WHEN** the board holds one accepted order and two offers
- **THEN** the accepted order is the first card, and the offers follow by deadline

#### Scenario: Offers appear in deadline order

- **WHEN** the board holds three offers with deadlines in Autumn, Spring and Summer
- **THEN** the cards list the Spring offer, then the Summer offer, then the Autumn offer

#### Scenario: A card shows what the order needs

- **WHEN** a crown offer for 54 planks with a $540 reward and a deadline in Spring 1203 is shown
- **THEN** its card shows the crown, the title, 54 planks, "by Spring 1203", $540, +2 favour and "If missed: favour −2"

#### Scenario: A neighbour's offer says that it goes by ship

- **WHEN** Mosshold offers an order that ends with summer
- **THEN** its card reads "With your own ship to Mosshold. Offer ends with summer" before the player accepts it, and the banner that announces it says "Your own ship has to bring it."

#### Scenario: Accept and decline enqueue commands

- **WHEN** the player taps Accept on an offer, and Decline on another
- **THEN** `acceptOrder` and `declineOrder` are enqueued for those orders

#### Scenario: Accept is disabled at the open limit

- **WHEN** two orders are accepted
- **THEN** every offer's Accept button is disabled

#### Scenario: Send is enabled when the stores hold enough

- **WHEN** an accepted crown order for 30 planks shows while the stores hold 29, and then 30
- **THEN** Send is disabled and the card reads "In stores 29 of 30", and then Send is enabled, the card reads "In stores 30 of 30" and Send enqueues `dispatchOrder`

#### Scenario: Giving up an order asks first

- **WHEN** the player taps Abandon on an accepted crown order for 19 planks
- **THEN** an alert reads "Give up the order for 19 planks?" and "The Crown's favour falls by 2.", and `abandonOrder` is enqueued only when the player confirms

#### Scenario: An old town's empty board says when the crown may ask

- **WHEN** the board holds no card in the second year or later
- **THEN** it does not read "No orders yet", and names the season in which the crown may next ask

#### Scenario: Favour readout lists perks

- **WHEN** the crown's favour is 6
- **THEN** the readout shows favour 6, the first step and "Research costs 3% less"

#### Scenario: The board locks after game over

- **WHEN** the game is over
- **THEN** every board button is disabled

### Requirement: Cards keep their places

While the order board is open, no card SHALL change its place or its height or go away, so a tap cannot land on another order. An order that ends, is declined, is given up or is filled SHALL stay as a faded card without buttons that says which. Offers issued since SHALL stand below. A board opened again SHALL be sorted, without closed cards. The one exception is accepting on a phone in landscape: an offer's card there keeps no room for what an accepted order adds, and only the first card is in view, so accepting it may move the cards below.

#### Scenario: Accepting keeps the height

- **WHEN** the player accepts an offer on the open board, on any screen but a phone in landscape
- **THEN** its card is as tall as before, and no card below it moves

#### Scenario: The buttons are not cut

- **WHEN** a card's buttons do not fit side by side, as at the largest text sizes, on any screen but a phone in landscape
- **THEN** they stack, each label whole, and on a touch screen each is 44 points tall

#### Scenario: The reward stays whole

- **WHEN** a card's parts do not fit side by side, as at the largest text sizes
- **THEN** they stack, the deadline below the issuer, and the reward stays on one line

#### Scenario: An offer ends under the open board

- **WHEN** the board is open with offer A, and a tick ends A and issues B
- **THEN** A's card stays in its place, reads "This offer has ended." and has no button, and B stands below it

#### Scenario: An order given up is gone from a new board

- **WHEN** the player gives up an order and opens the board again
- **THEN** the order has no card

### Requirement: A missed order stays on the board

For one season after an accepted order misses its deadline, a newly opened board SHALL show it first, as a faded card that names the favour lost and offers none to win. The history of closed orders SHALL drop the longest closed first.

#### Scenario: A missed order is still on the board

- **WHEN** an accepted order misses its deadline and the player opens the board within a season
- **THEN** its faded card reads "Missed. Favour −2."

### Requirement: The town waits while an offer is on the open board

While the order board is open and holds an offer the player could accept, or asks whether to give an order up, time SHALL NOT pass, so that no offer lapses meanwhile. While such an offer is on the board, the board SHALL say so below the cards. A command of the player's SHALL still be applied, at the cost of one tick, and a tick that accepts, declines or gives up an order SHALL NOT lapse another offer before its deadline. At the accept limit the town SHALL NOT wait unless it asks about giving an order up, so that a slot can come free.

#### Scenario: An offer does not lapse while the board is open

- **WHEN** the board is open with an offer a tick short of its end, at any speed
- **THEN** no tick runs and the offer stays, until the board closes

#### Scenario: An answer is applied at once

- **WHEN** the board holds two offers and the player accepts one
- **THEN** one tick runs, the order is accepted, and the town waits for the other

#### Scenario: A full board does not hold the town

- **WHEN** two orders are accepted and an offer waits on the open board
- **THEN** time passes

#### Scenario: The town waits behind the give-up question

- **WHEN** two orders are accepted, two offers are a tick short of their end and the board asks whether to give an order up
- **THEN** no tick runs until the player keeps the order or closes the board

#### Scenario: No offer lapses between giving up and answering

- **WHEN** the player gives the order up with both offers a tick short of their end
- **THEN** one tick runs, the order is failed, both offers stay and the town waits for an answer

### Requirement: Banners wait behind sheets

While any sheet covers the game, a banner SHALL wait and show after it closes, unless it has lapsed. An urgent banner waits too, except in the market's sheet, which shows it itself.

#### Scenario: An order missed behind a sheet

- **WHEN** the Ships sheet is open, an accepted order fails, and the player closes the sheet 10 seconds later
- **THEN** "Order missed" shows then

### Requirement: Order notifications

The game screen SHALL raise a banner when an order is offered, fulfilled or missed, and a lighter notice when one lapses. The banner for an offer SHALL name the issuer and the good, and SHALL say to accept it under "Orders" before the season at whose start it lapses, "in the menu" where Orders is a line in More. The banner for a fulfilled order SHALL name the reward. The banner for a missed order SHALL name the favour lost. An order the player gave up SHALL raise no such banner. Order banners SHALL queue behind the game-over and deficit banners.

#### Scenario: An offer raises a banner

- **WHEN** a tick emits `orderOffered`
- **THEN** the session shows a banner naming the issuer and the good

#### Scenario: The banner says when the offer ends

- **WHEN** an offer that lapses when spring begins is made to a player on an upright phone
- **THEN** its banner ends with "Accept it under "Orders" in the menu before spring.", and on a screen with an Orders button with "Accept it under "Orders" before spring."

#### Scenario: A fulfilled order raises a banner

- **WHEN** a tick emits `orderFulfilled` with a reward of $540
- **THEN** the session shows a banner naming $540

#### Scenario: A missed order raises a banner

- **WHEN** a tick emits `orderFailed` for an order whose deadline has passed
- **THEN** the session shows a banner naming the favour lost

#### Scenario: An order given up raises no banner

- **WHEN** the player gives up an accepted order
- **THEN** no "Order missed" banner shows

### Requirement: Orders chip in the HUD

The HUD SHALL show an orders entry with the count of accepted orders over the open limit and a mark when an offer waits. On iPad and Mac it SHALL be a capsule ("Orders 1/2") at the left of the menu buttons; on an iPhone and on Apple TV, whose top bar has no room for the word in either language, it SHALL be a round button with the count as its badge, and in the More menu of a phone in portrait it SHALL be an item. Activating it SHALL open or close the board. The entry SHALL be hidden in games without an active calendar.

#### Scenario: Chip counts accepted orders

- **WHEN** one order is accepted and an offer waits
- **THEN** the chip reads "Orders 1/2", its badge reads 1 and it shows the offer mark

#### Scenario: Chip is hidden without a calendar

- **WHEN** the world's calendar is inactive
- **THEN** the HUD shows no orders entry

#### Scenario: Chip opens the board

- **WHEN** the player taps the chip
- **THEN** the board opens

### Requirement: Order board layout

The order board SHALL be a column on the trailing edge, `OrderBoardLayout.width` points wide (340 on iPad and Mac, 300 on a phone in landscape, 520 on Apple TV), and SHALL sit between the menu buttons and the free space below them. Its frame SHALL be computed from the same inputs as the minimap card, the first-steps card and the build controls, and SHALL never overlap any of them:

- with the build rail (the minimap at the bottom right), it SHALL end 8 points above the minimap card, or above the tool strip row when the minimap is hidden; on a phone in landscape with the minimap hidden and no tool armed, it SHALL end at the bottom margin;
- with the dock (the minimap at the top right under the menu buttons), it SHALL begin 8 points below the minimap card and end above the dock and the tool strip;
- it SHALL never reach the build rail or the dock, which are on the leading edge and the bottom;
- the card list SHALL scroll inside whatever height is left, and the board SHALL be at least 160 points tall or not shown as a column (see compact widths below). Wherever the column cannot be given its 160 points, the board SHALL show as a sheet, and the inspector SHALL NOT make room for a board that is not shown as a column.

The first-steps card SHALL collapse to its capsule while the board is open. The inspector callout SHALL place itself in the area outside the board's frame, flipping to the other side of its building as it does for the minimap, so the inspector and the board stay open together in regular widths.

In a compact width (the phone, or a window where the callout, the board and the rail cannot fit together) one SHALL replace the other: opening the board SHALL close the inspector callout and clear the selection, and selecting a building SHALL close the board. On a phone in portrait the board SHALL be a sheet. On Apple TV the board SHALL be a focus column that takes focus when it opens and returns it to the map when it closes.

A phone in landscape is too short for that card, so its board SHALL take a short form, so that the first offer's Accept and Decline are in view when it opens with no accepted order and with the minimap hidden, as it is by default on a phone. Accepted orders stand above the offers and can push the first offer's buttons below the fold. The short form:

- the header SHALL count the waiting offers beside the title ("2 offers"), and leave the count out with none waiting or where it does not fit;
- the favour pills SHALL follow the cards;
- a card SHALL show the issuer and the deadline, then the good and quantity with the reward beside them, then what missing costs and the favour on one line, then the buttons side by side, each half the card wide and at least 44 points tall, then the status;
- an offer that is filled by ship SHALL show a ferry symbol beside the issuer, read by VoiceOver as "By ship", because the status line can be below the fold;
- text SHALL stop growing at accessibility size 1 on this board only, and at accessibility sizes the good and quantity SHALL lead, with the buttons next and the reward, favour, issuer, deadline and status below them. That is an offer's order; an accepted order SHALL keep its progress and status together with its buttons.

#### Scenario: Board stays clear of the minimap and the build rail

- **WHEN** the board frame is computed for every size class (phone landscape, iPad landscape and portrait, Mac window, Apple TV), with the minimap shown and hidden, in both the rail and dock layouts
- **THEN** it overlaps neither the minimap card, nor the build rail or dock, nor the tool strip row while the strip shows, nor the menu buttons, and lies inside the safe area

#### Scenario: Minimap at the top right pushes the board down

- **WHEN** the layout is the dock and the minimap is shown
- **THEN** the board starts 8 points below the minimap card

#### Scenario: Opening the board collapses the first-steps card

- **WHEN** the first-steps card is expanded and the board opens
- **THEN** the card shows as its capsule until the board closes

#### Scenario: Inspector and board coexist in regular widths

- **WHEN** the board is open on an iPad in landscape and the player selects a building
- **THEN** the inspector callout appears outside the board's frame, on the other side of the building if needed, and the board stays open

#### Scenario: One replaces the other in a compact width

- **WHEN** the board is open on a phone in landscape and the player selects a building, and then opens the board with a building selected
- **THEN** the first selection closes the board, and the second closes the callout and clears the selection

#### Scenario: Board is a sheet on a phone in portrait

- **WHEN** the board is opened on a phone in portrait
- **THEN** it shows as a sheet over the game and has no column frame

#### Scenario: The landscape phone's first offer can be answered

- **WHEN** the board opens with no accepted order on a phone in landscape at 667 × 375 or larger, in English or German, with or without a tool armed, at the default text size or accessibility size 1
- **THEN** Accept and Decline of the first offer are in view, each at least 44 points tall
