## MODIFIED Requirements

### Requirement: Routes button and route list

The HUD SHALL show a "Ships & islands" button when the player owns a port, a ship or town centers on two islands, or the world has a route. It SHALL open the "Ships & islands" list, whose Routes section has one row per route in ID order, except a home route that sails, which its ship's row shows. A row's title SHALL read "Route <n>" by list position, its stops line SHALL join the route's port stops with " → " (a player port reads "Your port (<x>, <y>)" from its anchor, a rival port "<rival name>'s port"), and its status SHALL read "Active", "Paused" or "Broken" followed by " · <n> ship" or " · <n> ships". Each row SHALL offer Pause or Resume, Assign ship and Delete, and tapping a row SHALL select it for the map overlay (tapping the selected row clears the selection). The list SHALL offer New Route, titled "Plan a route yourself", with a line that names several stops and trade with rivals.

#### Scenario: Routes button needs a port, ship or route

- **WHEN** the player owns a port
- **THEN** the "Ships & islands" button is shown
- **WHEN** the player owns no port, no ship and a town center on one island only, and the world has no route
- **THEN** the "Ships & islands" button is hidden

#### Scenario: Route list row text

- **WHEN** the world has one active route from the player's port anchored at (3, 4) to rival Mosshold's port, with one ship assigned
- **THEN** the row reads "Route 1", "Your port (3, 4) → Mosshold's port" and "Active · 1 ship"

#### Scenario: A home route that sails is listed once
- **WHEN** the world's only route is an active home route with one ship
- **THEN** the ship's row has "Stop" and the list has no route row; once the ship is off the route, the route has a row

#### Scenario: Pausing from the route list

- **WHEN** the player taps Pause on an active route's row
- **THEN** a `setRoutePaused(id:paused: true)` command is enqueued

### Requirement: Route mode

The player SHALL enter route mode from New Route in the route list, or from Route from here on any port's inspector, which adds that port as the first stop. Entering SHALL clear the selected tile, a pending placement, the tile menu and the route selection and SHALL reset the tool to inspect. While route mode is on, a world tap SHALL go to the route-authoring view-model (ports of any owner and water tiles add stops, land is rejected) and SHALL NOT select a tile or enqueue a command, a long-press SHALL do nothing, and the build palette and inspector SHALL be hidden. A bottom overlay SHALL list the stops and offer Undo (remove the last stop), Cancel and Commit. Its message SHALL read "Tap ports and water to add stops.", "Ships can't stop on land." after a rejected land tap, "A route needs at least two ports." after a commit with fewer than two ports, and "A red leg crosses land. Add water stops around it." after a commit with a red segment. A successful commit SHALL enqueue `CreateRoute` and leave route mode; a rejected commit SHALL stay in route mode.

The overlay SHALL also offer "Ports", a menu of every port in the world but the one that is the last stop: the player's own first, named by their island, then the rivals', named by their town. Picking one SHALL add it as the next stop, centre the map on it, and add the water stops in between when the straight line from the last stop crosses land. Undo SHALL then remove the port together with those stops. When no water joins the two, the port SHALL be added alone, and its leg is red as after a tap. The menu SHALL be disabled while it is empty.

#### Scenario: World taps add stops in route mode

- **WHEN** route mode is on and the player taps a water tile
- **THEN** the in-progress route gains a sea waypoint, the selected tile is unchanged and no command is enqueued

#### Scenario: Route from here starts at the port

- **WHEN** the player inspects a rival port and taps Route from here
- **THEN** route mode is on and its first stop is that port

#### Scenario: Long-press does nothing in route mode

- **WHEN** route mode is on and the player long-presses a tile
- **THEN** no tile menu is requested

#### Scenario: The overlay's buttons are not broken

- **WHEN** Undo, Cancel and Commit do not fit on one line, as in German on a narrow phone
- **THEN** Undo shows its symbol alone, and takes a line of its own where that is still too wide; no label breaks inside a word

#### Scenario: Commit message for a lone port

- **WHEN** the player commits a route with one port stop
- **THEN** the overlay reads "A route needs at least two ports." and route mode stays on

#### Scenario: Land tap message

- **WHEN** the player taps a land tile in route mode
- **THEN** the overlay reads "Ships can't stop on land." until the next accepted tap

#### Scenario: Undo removes the last stop

- **WHEN** the player has stops port A, sea, port B with a manifest for B and taps Undo
- **THEN** the stops are port A and sea, and B's manifest is gone

#### Scenario: Commit leaves route mode

- **WHEN** the player commits a route between two ports over open water
- **THEN** a `CreateRoute` command is enqueued and route mode is off

#### Scenario: A rival's port is picked by name

- **WHEN** the last stop is the player's port and the player picks "Mosshold" from Ports
- **THEN** Mosshold's port is the next stop, the map is centred on it and no command is enqueued

#### Scenario: A picked port brings its water stops

- **WHEN** the straight line from the last stop to the picked port crosses land, and water joins the two
- **THEN** water stops are added before the port, no leg is red, and one Undo removes the port and those stops

### Requirement: New Game offers rival towns

The New Game dialog SHALL name the layouts "Islands" and "One island" under the title "World". In Sandbox mode, one line under the picker SHALL say what the chosen one starts with; a scenario brings its own world and SHALL show no line. In Sandbox mode it SHALL open on "Islands", and starting with it SHALL create an island game (`world-terrain`). The seed, difficulty, culture and age SHALL keep their defaults. In Sandbox mode with the Archipelago layout, the dialog SHALL show a "Rival towns" toggle, on by default, and the committed world SHALL have rivals only when it is on. Selecting the Island Rivalry scenario SHALL set the layout to Archipelago and disable the layout picker.

#### Scenario: Toggle reaches the world

- **WHEN** the player picks Archipelago and Normal, turns "Rival towns" off and starts
- **THEN** the committed world has no rivals

#### Scenario: Island Rivalry locks the layout

- **WHEN** the player picks Scenario mode with Single Island selected and then selects Island Rivalry
- **THEN** the layout is Archipelago and the layout picker is disabled

#### Scenario: A new game opens on Islands

- **WHEN** the player opens New Game and starts without a change
- **THEN** the committed world is an island game on Normal with two rivals

#### Scenario: A scenario has no line

- **WHEN** the player picks Scenario mode
- **THEN** no line is shown under the "World" picker

#### Scenario: One island is one tap away

- **WHEN** the player opens New Game, picks "One island" and starts
- **THEN** the committed world is a single-island game and equals the one the build before this change creates

#### Scenario: Scenarios are no island games

- **WHEN** the player picks Scenario mode and Island Rivalry and starts
- **THEN** the committed world has the archipelago layout and is not an island game

## ADDED Requirements

### Requirement: Bring home from a port
The callout of an operational player port on an island other than home SHALL show, above its other actions, "Bring home to <home island>" and one main button "Bring <good> home" for the first good of `sea-transport` / "What a port can bring home" that is not on its way yet, with the units waiting. When there are more such goods, an "Other goods" button beside it SHALL list them. Tapping a good SHALL enqueue `bringHome` and close the callout.

#### Scenario: Two taps bring hops home
- **WHEN** the player taps the colony's port, where 12 hops wait, and then "Bring hops home"
- **THEN** exactly one `bringHome` command with that port and hops is enqueued, after two taps

#### Scenario: The button names what is there
- **WHEN** the colony has wood and no hops, and no garden stands there
- **THEN** the main button reads "Bring wood home"

#### Scenario: A port at home keeps its callout
- **WHEN** the player selects a port on the home island
- **THEN** no "Bring home" line is shown

### Requirement: A port shows and stops its home route
While a port has a home route, its callout SHALL show a line that names the goods, the home island, the ship and what it has on board, with a "Stop" button. Stop SHALL delete the route at once and SHALL NOT ask first, because one tap starts it again. The main button SHALL then offer the next good that is not on its way, as "Bring <good> home too", and SHALL be absent when there is none. The port SHALL NOT offer a good twice.

#### Scenario: The port says what sails
- **WHEN** a home route carries hops to Ashford, its ship has 40 on board, and the player taps the colony's port
- **THEN** the callout reads "Hops sail to Ashford" and "Ship 1 · 40 hops on board", offers Stop, and does not offer hops again

#### Scenario: Stop ends the route
- **WHEN** the player taps Stop
- **THEN** one `deleteRoute` command for that route is enqueued, and the callout offers "Bring hops home" again

#### Scenario: More goods join the ship
- **WHEN** hops already sail home and 28 wood wait at the port
- **THEN** the main button reads "Bring wood home too", although no ship is free

### Requirement: A port leads past what stands in the way
When something stands in the way of a port's first home route, its callout SHALL say so in plain text on the callout's own ground, not in the colours of a problem, and SHALL offer the next step as its main button. Without a port at home: "<home island> needs a port first." and "Show me", which moves the camera home to a free port site and opens the build tray at the port. Without a free ship and no shipyard: a line that says what the ship is busy with, that all ships are, or that there is no ship yet, and "Show me a place for a shipyard", which does the same for a shipyard. Without a way by sea: "No way by sea from here.", with no button.

#### Scenario: A busy ship is no error
- **WHEN** the player's only ship brings hops from Kelpwall and the player taps a port on Stillwick
- **THEN** the callout says that the ship is busy with the hops from Kelpwall and offers "Show me a place for a shipyard", with no problem styling

#### Scenario: A missing home port is one tap away
- **WHEN** home has no port and the player taps "Show me"
- **THEN** the camera is centred on a free port site of the home island and the build tray shows the port

#### Scenario: No shipyard before the ship is full
- **WHEN** the player's only ship sails this port's own home route
- **THEN** the callout never mentions a shipyard

### Requirement: Show me lands where a port can stand
Every "Show me" that leads to a missing port or shipyard, and "Show me <colony island>", SHALL centre the camera on the free site for that building with the shortest road to that island's town center, ties by `y`, then by `x`. When a port of the player already stands on the colony island, "Show me <colony island>" SHALL centre on that port.

#### Scenario: Kelpwall opens at the shore
- **WHEN** the player taps "Show me Kelpwall" and has no port there
- **THEN** the camera's centre tile lies on a site where a port can be placed

#### Scenario: An existing port is shown
- **WHEN** the player has a port on Kelpwall and taps "Show me Kelpwall"
- **THEN** the camera's centre tile lies on that port

### Requirement: A new home route is announced
When a `bringHome` command makes a route or adds a good to one, a banner SHALL say that the good is on its way, between which islands, and in about how many seconds at 1× the first load is home. It SHALL say that a tap on the port stops it. It SHALL offer "Follow ship", which moves the camera to the ship and keeps it there until the ship reaches port, the player moves or taps the map, or a panel or sheet opens, and "Undo", which deletes the new route or takes the added good off it. A ship that lies in port when following starts SHALL be followed for 20 seconds, and on to the next port if it puts out in that time. When the command changed nothing because something came in the way meanwhile, a banner SHALL say what.

#### Scenario: The banner says when the hops arrive
- **WHEN** a new home route's ship needs 200 ticks to its first stop and back home
- **THEN** the banner reads that the first load is home in about 20 seconds

#### Scenario: Undo takes the route back
- **WHEN** the player taps Undo on the banner of a new route
- **THEN** a `deleteRoute` command for that route is enqueued

#### Scenario: Following ends with a touch
- **WHEN** the camera follows the ship and the player pans the map
- **THEN** the camera stays where the player puts it

#### Scenario: Following lasts the trip
- **WHEN** the followed ship is at sea for more than 20 seconds
- **THEN** the view stays with it until it reaches port

#### Scenario: A ship that waits in port
- **WHEN** the followed ship lies in port and does not put out for 20 seconds
- **THEN** following ends

#### Scenario: A panel ends following
- **WHEN** the camera follows the ship and the player opens the build drawer, the stocks, the orders board or a sheet
- **THEN** following ends, and a panel that was already open leaves it alone

### Requirement: Ships and islands
The "Ships & islands" list SHALL have three sections: the open wish of "A house asks for the luxury", if any; the player's islands; and the ships with their routes. The player's islands SHALL be those with a building of the player's: home first, then the colony island, then the rest. An island's row SHALL show its name and its population, or "Your island" when nobody lives there, and in an island game that the luxury's crop grows there; tapping it SHALL close the list and move the camera to that island's town center, or to the player's oldest building there when it has none. A ship's row SHALL say "At anchor", its cargo and the two islands it sails between (only the island it sails to, when it carries nothing that its last stop loads), its cargo and the island in whose port it lies, what it waits for there, or that it turns back, and tapping it SHALL close the list and follow the ship. While a ship waits in port, its row SHALL say instead "Waiting for <good>" when the port cannot give the good its current action loads, "Waiting: the port is full" when the player's port cannot take what it unloads, "Waiting: no buyer for <good>" when a rival's port does not buy what it unloads, and "Waiting: the ship is full" when the ship has no room for what it loads. The row of a ship on a home route SHALL have a "Stop" button that does what the port's does. Rivals' islands SHALL be listed last, under their town's name. An island with a rival's town SHALL be listed once, as the rival's, even when a building of the player's stands on it. On iPhone in portrait the island's name in the top row SHALL be a button that opens the list; in every other layout the menus SHALL hold a "Ships & islands" button.

#### Scenario: An island is two taps away
- **WHEN** an iPhone player in portrait taps the island's name and then "Kelpwall"
- **THEN** the list is closed and the camera is centred on Kelpwall's town center

#### Scenario: A ship says what it does
- **WHEN** the player's only ship carries 40 hops to Ashford
- **THEN** its row names 40 hops and Ashford

#### Scenario: A ship in port does not claim to sail
- **WHEN** the player's only ship lies in Kelpwall's port
- **THEN** its row names Kelpwall and no other island

#### Scenario: A waiting ship says what for
- **WHEN** the player's only ship waits in Kelpwall's port for hops the port does not have
- **THEN** its row reads "Waiting for hops", in German "Wartet auf Hopfen"

#### Scenario: A rival that stopped buying is named as the reason
- **WHEN** the player's ship tries to unload planks at a rival's port whose town buys no more planks
- **THEN** its row reads "Waiting: no buyer for planks", in German "Wartet: Kein Käufer für Bretter"

#### Scenario: The list stops a route
- **WHEN** the only ship sails a home route and the player taps Stop in its row
- **THEN** one `deleteRoute` command for that route is enqueued and the list stays open

#### Scenario: A free ship is easy to spot
- **WHEN** a ship is idle without a route
- **THEN** its row reads "At anchor"

#### Scenario: A list in a one-island game
- **WHEN** a single-island game has no port, ship or route
- **THEN** the island's name in the top row is no button and no menu offers the list

### Requirement: A house asks for the luxury
In an island game, when the player has three inhabited houses of citizens or higher and one of citizens stands on an island where the luxury's crop does not grow, the game SHALL show one banner, once per game. It SHALL say that the first citizens want their luxury, that with it they pay more tax and can move up later, and that its crop does not grow here but does on the colony island, by name, another island of the player's.

"Show me <island>" SHALL move the camera as "Show me lands where a port can stand" says and start the sailing steps. "Not now" SHALL close the banner. The banner SHALL close by itself after 20 seconds, which counts as "Not now". It SHALL NOT pause the game or take the focus.

Afterwards the wish SHALL stay at the top of the "Ships & islands" list, with the same "Show me" button, until the player has brought that good or its raw good home by ship. That the question was asked SHALL persist with the save. It SHALL NOT be asked once a ship sails a route that brings that good or its raw good home, or has brought it.

#### Scenario: The house asks once
- **WHEN** no ship brings hops or beer home, the third house at home becomes citizens, the player taps "Not now", and a fourth house becomes citizens
- **THEN** the banner is shown once, and none for the fourth, in this session or after a save and load

#### Scenario: A small town does not ask yet
- **WHEN** the player has two inhabited houses of citizens, an empty one, and a rival has more
- **THEN** no banner is shown

#### Scenario: The wish stays when houses are lost
- **WHEN** a house has asked, and the town then falls below three houses of citizens and grows again
- **THEN** the wish stays in "Ships & islands" all along, and no second banner is shown

#### Scenario: Not now leaves a way back
- **WHEN** the player has tapped "Not now" and opens "Ships & islands"
- **THEN** the wish is its first row and offers "Show me Kelpwall"

#### Scenario: A house that lacks more asks too
- **WHEN** the third house of citizens is there, the first has room for a resident, and its store holds no bread, tools, cloth or beer
- **THEN** the banner is shown

#### Scenario: Sailors are not asked
- **WHEN** a route already brings hops home and the third house becomes citizens
- **THEN** no banner is shown

#### Scenario: Nobody asks in other games
- **WHEN** three houses are citizens in a single-island game
- **THEN** no banner is shown

### Requirement: Sailing steps
After "Show me" a "Set sail" card SHALL take the place of the First steps guide, with four steps: build a port on the colony, by name; plant 2 of the culture's gardens beside it, on the same island; build a port and the luxury's workshop at home; bring the raw luxury home. Only the player's operational buildings SHALL count. The last step SHALL be met while a ship sails a route that brings that good or the finished one home, and for good once such a route has landed it there. Each step SHALL be met by itself, in any order, as the world stands, also by what was built before the card appeared or before the game was loaded, and SHALL then stay met for the session. The card SHALL follow the First steps guide in its collapsed form, its place and its yielding to panels. The screen SHALL make the same room for it as for the guide: notices, the touch hint, the event chip and the minimap. Tapping an open step SHALL do what "A step opens the build tray" says, and "Show me" SHALL do the same for the first open step on the colony. The card's arrow SHALL fold it into its capsule, the menu's "Hide Set Sail" SHALL close it, and "Show me" in the "Ships & islands" list SHALL bring it back. The card SHALL leave when all four steps are met. Without "Show me" it SHALL NOT appear.

#### Scenario: The steps wait for Show me
- **WHEN** the house has asked and the player tapped "Not now"
- **THEN** no "Set sail" card is shown

#### Scenario: Built at home first
- **WHEN** the player owns an operational port and brewery at home and nothing on the colony, and then taps "Show me Kelpwall"
- **THEN** the card shows 1 of 4, with the third step met and the others open

#### Scenario: Ports count on their island
- **WHEN** the player owns an operational port at home and none on the colony
- **THEN** the first step is open

#### Scenario: The route meets the last step
- **WHEN** a route with a ship loads hops on the colony and unloads them at home
- **THEN** "Bring the hops home" is met

#### Scenario: A loaded game shows what it had done
- **WHEN** all four steps were done, the route was then deleted, and the game is saved and loaded
- **THEN** all four steps are met

#### Scenario: A closed card comes back
- **WHEN** the player closes the card and taps "Show me Kelpwall" in the list
- **THEN** the card is shown with the steps already met

### Requirement: A step opens the build tray
Tapping an open step of the "Set sail" card SHALL move the camera to the island it names, at its port or else at a free site for one, and open the build tray at the missing building: the port, the garden, or at home the workshop once the port stands. The step that brings the crop home SHALL instead select the colony's port, whose card holds that button, while one stands; without one it SHALL do what the port's step does. A step whose missing buildings are all being built SHALL only move the camera. On iPhone the open tray SHALL NOT cover the plot of a port at that place: a closer zoom SHALL go back to one where it is free.

#### Scenario: Show me leads to the port
- **WHEN** the player has no port on Kelpwall and taps "Show me Kelpwall" in the banner
- **THEN** the camera's centre tile lies on a site where a port can be placed, the "Set sail" card is up, and the build tray is open at the port

#### Scenario: The next step is one tap away
- **WHEN** a port stands on Kelpwall and at home, and the player taps the step for the home island
- **THEN** the build tray is open at the brewery

#### Scenario: The tray leaves the place free
- **WHEN** the map is at its closest zoom and the player taps "Show me Kelpwall" on a screen of 375 by 667 points, upright or on its side
- **THEN** the plot of a port at the camera's centre lies on the screen and clear of the open tray

#### Scenario: The last step opens the port
- **WHEN** the first three steps are met and the player taps "Bring the hops home"
- **THEN** Kelpwall's port is selected, with the button "Bring hops home"

### Requirement: The house card says what the luxury brings
In an island game, the card of a player's house of citizens SHALL say, below the line for its next tier, that its luxury would bring $2 more tax, or that it has the luxury and pays that much more. The first of the two SHALL wait until a house has asked or a ship has brought the luxury or its raw good home, and SHALL NOT show while the market that serves the house also serves a merchants' house.

#### Scenario: The house card says what a beer brings
- **WHEN** a house has asked, a house of citizens without beer is selected, and it gets a beer
- **THEN** its card reads "Beer would bring $2 more tax", and then "Has beer: $2 more tax"

#### Scenario: The house card waits for the question
- **WHEN** a house of citizens without beer is selected before any house has asked and before a ship has brought beer or hops home
- **THEN** its card says nothing about beer beyond the line for its next tier

#### Scenario: The house card promises no beer that merchants get
- **WHEN** a house has asked, and a house of citizens without beer shares its market with a merchants' house
- **THEN** its card does not say that beer would bring more tax

### Requirement: The first luxury after sailing
In an island game, the first time a house on the home island gets a unit of its culture's luxury to keep, or moves up to merchants, after a ship has brought that luxury or its raw good home, a banner SHALL say so: the good is there thanks to that ship, the island it came from, by name, and that the family now pays more tax. A landing SHALL count only when the ship's route loads that good on an island other than home, and that island SHALL be the one named; other cargo counts for nothing, and the next trip that does load it gets the credit. It SHALL show once per game.

#### Scenario: The ship gets the credit
- **WHEN** hops from Kelpwall have been unloaded at home and a house of citizens becomes merchants
- **THEN** the banner names Kelpwall, and the next house shows none

#### Scenario: The ship gets the credit for a beer the citizens keep
- **WHEN** hops from Kelpwall have been unloaded at home, the store has no bread, tools or cloth, and the first beer reaches it
- **THEN** a house of citizens takes the beer, the banner names Kelpwall, and the next house shows none

#### Scenario: Cargo the route does not load gives no credit
- **WHEN** a ship lands hops at home that its route does not load, and later hops from Kelpwall that it does
- **THEN** the merchants after the first landing show no banner, and the first after the second name Kelpwall

#### Scenario: Imported beer gives no credit
- **WHEN** a house becomes merchants on imported beer and no ship has brought hops or beer home
- **THEN** the banner is not shown

### Requirement: A ship that waits too long
In an island game, when the player has a ship and no route has existed by the end of the third year, a banner SHALL say once that the ship is still at anchor and what the colony island has to fetch, by name and amount. Its button "Ships & islands" SHALL open that list. The banner SHALL close by itself like any other, SHALL show at most once per game, and SHALL NOT count as the house's question. While the ship has no route and a port is missing, the ship's row in the list SHALL say on which islands a port is needed.

#### Scenario: An idle ship speaks up once
- **WHEN** an island game reaches the end of its third year, no route has ever existed and the colony holds 40 wood and 20 planks
- **THEN** a banner names the ship, Kelpwall, 40 wood and 20 planks, and no such banner is shown again after a save and load

#### Scenario: A ship in use stays quiet
- **WHEN** a route was made in the second year
- **THEN** the banner is not shown

#### Scenario: The house still asks
- **WHEN** the idle ship's banner was shown and the third house becomes citizens later
- **THEN** the house's question is shown

#### Scenario: The ship's row says what is missing
- **WHEN** the player has a port at home and none on the colony, and the ship has no route
- **THEN** its row reads "At anchor. Kelpwall needs a port."

### Requirement: A planned route without a ship says so

When a route the player committed in the route planner exists and no ship sails it, the game SHALL show a note card titled "Route needs a ship" with the button "Ships & islands". While a player ship is idle with no route the card SHALL read "It carries nothing until a ship sails it.", else "Build one in a shipyard.". The button SHALL open "Ships & islands" with that route's row in view. The card SHALL leave once the route has a ship or is deleted, and after the same time as the other notes. It SHALL take the place of the note about an idle ship. A route from "Bring … home" SHALL NOT raise it.

#### Scenario: A committed route with a free ship

- **WHEN** the player commits a route while a ship is idle
- **THEN** the card reads "It carries nothing until a ship sails it." and its button opens the list at that route

#### Scenario: The route gets its ship

- **WHEN** a ship is assigned to the route
- **THEN** the card is gone

#### Scenario: A good is brought home

- **WHEN** the player taps a good to bring home
- **THEN** no such card shows

### Requirement: A garden names the island it grows on
A placement rejected with `wrongClimate` SHALL say that the crop does not grow on this island, and SHALL name an island where it does: the colony island when the player owns it and the crop grows there, and otherwise the nearest of the player's islands, by distance between town centers. In the build tray and drawer, a garden that cannot grow on the island in view SHALL show the name of that island in place of its price, and SHALL stay selectable.

#### Scenario: Hops name Kelpwall
- **WHEN** the player places a hop garden at home in an island game whose colony is Kelpwall
- **THEN** the message reads "Hops don't grow here. They grow on Kelpwall."

#### Scenario: The colony is named before a nearer island
- **WHEN** the player places a hop garden at home, and another island of theirs that grows hops is nearer than the colony
- **THEN** the message names the colony

#### Scenario: The tile says where
- **WHEN** the camera is on the home island and Cultivation is researched
- **THEN** the hop garden's tile reads "On Kelpwall"

#### Scenario: Other games keep the price
- **WHEN** the build tray is open in a single-island game
- **THEN** the hop garden's tile shows its price
