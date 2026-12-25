## Context

What the code does today:

- `Systems.swift` runs a producer while its inputs are in the building, takes them out at the end of the cycle and, for a shipyard, calls `emitShip`. The recipe is 20 wood and 10 planks in 200 ticks (20 seconds at normal speed). Nothing asks whether a ship is wanted.
- No building can be paused. Only routes can.
- `World.activeRecipe(of:)` already returns nothing for a finished monument. Production, the porters' supply, the icon and problem text, and the statistics all ask it.
- Porters fill a consumer up to twice its recipe. A shipyard so holds up to 40 wood and 20 planks. That stock counts as the island's, and building sites can draw on it.
- Rivals build a port and get their ship without a shipyard. No scripted player builds a shipyard; the island one uses the ship it starts with.
- The port's callout offers "Show me a place for a shipyard" whenever no ship is free, also to a player who has a shipyard.
- The renderer loops the yard's five frames, keel to launch, whatever the yard does.
- No walkthrough or test town waits for a shipyard to finish a ship: `-uiTestSeedShore` and `-uiTestSeedShips` put ships in the water directly.

## Goals / Non-Goals

**Goals:** no ship and no wood spent that the player didn't ask for; the first route as quick as today; one tap for each further ship.

**Non-Goals:** a pause for every building, a queue, new prices or build times, a way to sell ships.

## Decisions

### D1: The first ship is ordered with the building
A player who places a shipyard wants a ship. The callout that sent them there said "a shipyard builds you another one", and a yard that then does nothing would look broken. The $350 and the materials of the yard are the decision; a second tap adds nothing. The rule holds for every new yard, not only the first in the town. Whoever wants the yard without the ship can cancel for free.
*Alternative:* the player orders every ship. Rejected: one more step on the longest way in the game, at its least explained place.

### D2: One flag, and only a launch sets it
`Building` gets `awaitsShipOrder: Bool`, false by default. A launch sets it. The command `orderShip(EntityID, Bool)` clears it (order) or sets it (cancel). `activeRecipe(of:)` returns nothing for a building that awaits an order. That stops production, supply, the "waiting for wood" icon and the statistics at once, with no second rule for each.

New yards need no code: false means that a ship is being built.
*Alternative:* a count of ships on order. Rejected for now: a ship takes 20 seconds, a town needs a few, and a count needs a stepper on the card. The flag can become a count later.
*Alternative:* a pause for every building. Rejected: it solves another problem, and a paused yard that is switched on again would still build until somebody stops it.

### D3: Nothing is paid or reserved up front
Porters bring the goods after the order, as for every workshop, and the launch uses them up. An order is never refused for want of materials: it waits, and the card and the map say "Waiting for wood", as for every other building. The button names the cost before the tap.
*Alternative:* take 20 wood and 10 planks from the stores at the tap. Rejected: it needs a rule for a refund, for two islands and for part payment, and wood would jump to the yard without a porter.

### D4: Supplied for one ship
The supply target of a shipyard is its recipe once, not twice. With twice, an order for one ship would draw wood for two, and the second half would lie in the yard until the next order. Other workshops keep twice.

### D5: Cancel, demolition, fire
- **Cancel** stops the porters. Those on their way still deliver. The goods and the work done stay in the yard, and the next order goes on from there. Cancelling also clears the stalled mark, so the yard does not count as stuck.
- **Demolition** is as today: the yard and its stock are gone, its ships stay.
- **Fire** is as today: no work while it burns. The order stands if the yard survives.
- **Undo** of a placement is as today: it needs an untouched yard with nothing in store.

### D6: Old saves finish the ship they are on
A save without the field reads as false. Its yards build one more ship, then wait. A ship half built is finished, and a yard still under construction behaves like a new one. The price is at most one ship per yard that the player may not want, and they can cancel it. Goods beyond one ship's stay in the yard for the next one. Idle ships stay.
*Alternative:* old yards start without an order. Rejected: a ship half built would stop without a reason the player can see, and a yard under construction would need a rule of its own.

### D7: Save format and determinism
The field is written like the other late additions to `Building` and read with a default, so the save version stays. An older app ignores it and builds on as it does today. The command goes through the command queue like every other, so a replay gives the same world. The one exception to old apps: a save made while an order still waits in the queue names a command they don't know, so they can't read it.

### D8: Rivals keep what they do
They have no shipyard. Should one ever get a yard, it would build one ship and stop, because the command only works on the player's.

### D9: The card
One line and one button, in the styles the card already has (canvas, page "Shipyard: ships to order"):

| State | Line | Button |
|---|---|---|
| No order | No ship on order | green: "Order a ship", below it "20 wood, 10 planks" |
| Ordered, goods missing | Ship on order | paper: "Cancel the order"; the problem line says what is missing |
| Being built | Ship ready in 0:14 | paper: "Cancel the order" |
| Game over | as above | grey: "Order a ship", below it "The game is over" |
| Yard under construction, on fire or in ruins | none | none |

The cost comes from the recipe in the data, so the button can't differ from what is used. The button follows a waiting command, so a tap while the game is paused shows at once.

### D10: The port's callout
When no ship is free and the player has a shipyard, the callout says what to do there and "Show me the shipyard" moves the camera to it and opens its card. A yard with a ship on order goes before one without, then the lower ID. The button stays when a ship is on order, because that yard may lack wood and its card says so. Without a shipyard nothing changes.

### D11: The yard at rest
A yard that awaits an order shows its existing frame 4, the empty slipway, without moving. Today every yard seems to launch a ship every 13 seconds. The picture exists, so there is no new art.

## Risks / Trade-offs

- **A player doesn't notice that the yard has stopped.** The slipway is empty, the card says "No ship on order", and the port's callout leads there when a ship is missing.
- **A double tap orders and cancels.** Nothing is lost, and the button shows which state holds.
- **Somebody wants five ships.** Five taps, 20 seconds apart. If the playtests show that this hurts, D2's flag becomes a count.
- **No message says that a ship is ready.** As today. If testers miss it, it is a banner of its own.
