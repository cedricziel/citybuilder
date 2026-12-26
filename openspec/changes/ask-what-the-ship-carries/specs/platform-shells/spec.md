## ADDED Requirements

### Requirement: Entering route mode

The player SHALL enter route mode from New Route in the route list, or from Route from here on any port's inspector, which adds that port as the first stop. Entering SHALL clear a pending placement, the tile menu and the route selection and SHALL reset the tool to inspect. While route mode is on, the build palette and the inspector SHALL be hidden.

#### Scenario: Route from here starts at the port

- **WHEN** the player inspects a rival port and taps Route from here
- **THEN** route mode is on and its first stop is that port

### Requirement: Map taps in route mode

While route mode is on, a tap on a port of any owner or on water SHALL add a stop, and a tap on land SHALL be rejected. A tap SHALL NOT select a tile or enqueue a command, and a long-press SHALL do nothing.

#### Scenario: World taps add stops in route mode

- **WHEN** route mode is on and the player taps a water tile
- **THEN** the in-progress route gains a sea waypoint, the selected tile is unchanged and no command is enqueued

#### Scenario: Long-press does nothing in route mode

- **WHEN** route mode is on and the player long-presses a tile
- **THEN** no tile menu is requested

### Requirement: Ports by name in route mode

The route planner SHALL offer "Ports", a menu of every port but the last stop: the player's own first, named by their island, then the rivals', named by their town. Picking one SHALL add it as the next stop, centre the map on it, and add water stops when the straight line there crosses land. When no water joins the two, the port SHALL be added alone, and its leg is red. The menu SHALL be disabled while it is empty.

#### Scenario: A rival's port is picked by name

- **WHEN** the last stop is the player's port and the player picks "Mosshold" from Ports
- **THEN** Mosshold's port is the next stop, the map is centred on it and no command is enqueued

#### Scenario: A picked port brings its water stops

- **WHEN** the straight line from the last stop to the picked port crosses land
- **THEN** water stops are added before the port, no leg is red, and one Undo removes the port and those stops

### Requirement: Undo in route mode

Undo SHALL remove the last stop, and a port picked from "Ports" together with the water stops that came with it. The goods of a port that is no longer a stop SHALL go with it.

#### Scenario: Undo removes the last stop

- **WHEN** the player has stops port A, sea, port B with a manifest for B and taps Undo
- **THEN** the stops are port A and sea, and B's manifest is gone

#### Scenario: The overlay's buttons are not broken

- **WHEN** Undo, Cancel and Commit do not fit on one line, as in German on a narrow phone
- **THEN** Undo shows its symbol alone, and takes a line of its own where that is still too wide; no label breaks inside a word

### Requirement: A row for each port of the route

The route planner SHALL list the route's ports in order, each as a row with its number, its name and a "Goods" button of at least 44 points, which opens the manifest editor for that port. A port of the player SHALL be named by its island, a rival's by its town. Water stops SHALL NOT be listed. When the rows don't fit, they SHALL scroll, and the row of a port just added SHALL be in view. No text SHALL be cut off.

#### Scenario: Ports are rows and water stops are not

- **WHEN** the route is a rival's port in Mosshold, two water stops and the player's port on Ashford
- **THEN** the planner lists "1 Mosshold's port" and "2 Your port on Ashford", and nothing else

#### Scenario: Goods opens that port's editor

- **WHEN** the player taps "Goods" in the second row
- **THEN** the manifest editor opens for the second port

### Requirement: A row says what the ship does there

A row SHALL say what the ship does at its port: "No goods yet" without an action, otherwise a line for each action, such as "Load 20 planks" or, at a rival's port, "Buy 20 planks · $10 each". With three actions or more it SHALL show the first and how many more there are. A port that is stopped at twice SHALL show the same goods in both rows.

#### Scenario: A row names the goods and the price

- **WHEN** the player sets "buy 20 planks" at a rival's port that sells planks for $10
- **THEN** its row reads "Buy 20 planks · $10 each", in German "20 Bretter kaufen · je $10"

#### Scenario: Many actions are counted

- **WHEN** a port has three actions, the first "load 20 planks"
- **THEN** its row reads "Load 20 planks" and "and 2 more"

### Requirement: The route planner says what comes next

The route planner's message SHALL say what is missing: stops while there are fewer than two ports, then goods, then water stops around a red leg. When nothing is missing but a good is loaded at some port and unloaded at none, it SHALL read "No port unloads <good>."; for a good that is unloaded and nowhere loaded, "No port loads <good>.". This is a hint, and Commit SHALL NOT refuse the route for it. When nothing is missing and every good goes both ways it SHALL read "Ready. Tap ports and water to add more stops." After a rejected land tap it SHALL read "Ships can't stop on land." until the next accepted tap.

#### Scenario: Two ports ask for goods

- **WHEN** the route has two ports and no goods
- **THEN** the message reads "What should the ship carry? Tap Goods."

#### Scenario: Goods make the route ready

- **WHEN** the route has two ports and no red leg, loads 20 planks at one port and unloads them at the other
- **THEN** the message reads "Ready. Tap ports and water to add more stops."

#### Scenario: A good that only goes one way

- **WHEN** the route has two ports, no red leg and "load 20 planks" at one port and nothing else
- **THEN** the message reads "No port unloads planks.", in German "Kein Hafen entlädt Bretter.", and Commit takes the route

#### Scenario: A red leg is not ready

- **WHEN** the route has two ports, goods and a red leg
- **THEN** the message reads "A red leg crosses land. Add water stops around it."

#### Scenario: Land tap message

- **WHEN** the player taps a land tile in route mode
- **THEN** the overlay reads "Ships can't stop on land." until the next accepted tap

### Requirement: Commit needs ports, a way and goods

A successful Commit SHALL enqueue `CreateRoute` and leave route mode. Commit SHALL refuse a route with fewer than two ports, then one with a red leg, then one where no port has an action. A refused Commit SHALL stay in route mode, keep the route and say why as a warning, until the player adds or removes a stop or saves goods. A route that only unloads SHALL be accepted. Cancel SHALL discard the route.

#### Scenario: Commit message for a lone port

- **WHEN** the player commits a route with one port stop
- **THEN** the overlay reads "A route needs at least two ports." and route mode stays on

#### Scenario: Commit without goods is refused

- **WHEN** the player commits a route between two ports over open water without goods
- **THEN** no command is enqueued, route mode stays on and the message reads "No goods yet: the ship would sail empty."

#### Scenario: Saved goods clear the refusal

- **WHEN** Commit was refused for missing goods and the player saves "load 20 planks" at one port
- **THEN** the message is no longer a warning, and Commit enqueues the route

#### Scenario: Commit leaves route mode

- **WHEN** the player commits a route between two ports over open water, with goods at one of them
- **THEN** a `CreateRoute` command is enqueued and route mode is off

## REMOVED Requirements

### Requirement: Route mode

**Reason**: One requirement held seven behaviours, and the list, the message and Commit change here.
**Migration**: "Entering route mode", "Map taps in route mode", "Ports by name in route mode", "Undo in route mode", "A row for each port of the route", "A row says what the ship does there", "The route planner says what comes next" and "Commit needs ports, a way and goods" replace it, with the "Ports" menu that `add-reason-to-sail` adds to it. All its scenarios keep their titles; only "Commit leaves route mode" now has goods.
