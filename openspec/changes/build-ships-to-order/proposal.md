## Why

A shipyard never stops. Each time its recipe completes it launches a ship and starts the next one, and nothing in the game can pause it. At full supply that is 3 ships a minute: 60 wood and 30 planks, or 90 wood in all, the work of more than four lumberjack huts. A tester's 0.2.20 town ended with 5 idle ships that nobody asked for and too little wood to build.

A port's callout now sends players without a free ship to a shipyard, so many more towns will have one.

## What Changes

- **A shipyard builds a ship when the player orders one.** The first ship is ordered with the building, so the first route needs no extra tap. After each launch the yard waits for the next order.
- **The order is one button on the shipyard's card**: "Order a ship", with "20 wood, 10 planks" under it. While a ship is on order the button reads "Cancel the order". One line above says how it stands: "No ship on order", "Ship on order" or "Ship ready in 0:14".
- **Porters bring the materials after the order**, for one ship and no more. Today they fill the yard for two.
- **Cancelling costs nothing.** What lies in the yard stays there, still counts as the island's stock and can go into other buildings.
- **A port's callout leads to the shipyard the player has**, not to a place for a second one.
- **A yard without an order looks at rest**: the empty slipway, standing still.

In an old save each shipyard finishes the ship it is working on, then waits.

Not covered: orders for several ships at once, selling idle ships, a banner when a ship is launched.

## Capabilities

### New Capabilities
- (none)

### Modified Capabilities
- `port-and-shipyard`: "Shipyard building kind", and new "Ships are built to order", "A shipyard is supplied for one ship".
- `platform-shells`: new "The shipyard's card takes orders", "A port leads to the shipyard the player has".
- `rendering-2_5d`: "Port and shipyard animate while operational".

## Impact

- **CityCore**: one saved field on `Building`, one command, one condition each in `activeRecipe(of:)`, the launch and the supply target. No new save version.
- **CityUI, CityRender2D**: the button, the line, the callout's texts and button, one still frame.
- **Rivals**: no change. They never build a shipyard.
- **Balance**: no scripted player builds a shipyard, so no balance measurement changes. Towns with one keep their wood.
- **Design**: before and after are on the canvas [Citybuilder: the building card and the market](https://claude.ai/artifact/KWdnDudTbpdHF3PasJq1KL), page "Shipyard: ships to order".
