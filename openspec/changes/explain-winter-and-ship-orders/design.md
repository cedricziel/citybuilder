## Context

`World.isCropWinter` halves the speed of crops. A farm makes 1 food in 40 ticks, 80 in winter. A house eats `(residents + 1) / 2` food every 100 ticks. A season has 600 ticks, one minute at normal speed. `runningShort` is the issue of a hungry house, and its text comes from `problemText`. The statistics keep the residents and the goods of the last 40 seasons in the save.

## Goals / Non-Goals

**Goals:** the player hears about winter before it comes, with numbers of their own town. A player who accepts an order by ship knows what to do next.

**Non-Goals:** changing winter, a food planner, sending a ship from the order's card.

## Decisions

### D1: The forecast

`World.winterFood(on: IslandID) -> WinterFood` returns:

- `farms`: the player's operational farms on the island whose road reaches a store. An idle farm feeds nobody.
- `feeds`: the people they feed in winter, rounded down: 2 people for each food made in 100 ticks. One farm feeds 2.5 people, 3 farms feed 7.
- `residents`: the people living there.
- `lasts`: whether the food in the island's stores plus what the farms make in 600 winter ticks covers 6 meals of every house. A farm delivers whole units, so each farm counts 7 for a winter, not 7.5.
- `isWinterTheMainCause`: whether winter costs the houses more food than was already missing in summer. With M for the houses' meals and S for the farms' summer output, both as whole units over one season, it is `2 × M ≤ 3 × S`. An exact match counts as true. 3 farms and three houses of 6 give M = 54 and S = 45, so it is true: 108 ≤ 135.

The numbers come from the game data and the constants for season and meal, not from copies. Speed-ups, blight and travel are left out, so the text says "about".

- *Alternative: how many farms are missing.* The player asked for it. But bought food, stores and new houses change the answer within the season, and a town that builds exactly that number still goes hungry when one farm burns. The card gives both sides of the sum instead. Rejected.

### D2: When the card comes

On the first tick of autumn the session asks for the island with the most residents. The card comes when `lasts` is false and residents live there, and one of these is true:

- No kept winter has been lived through with residents: this is the town's first one.
- The last winter ended with fewer residents than the autumn before it.

Both are read from the statistics, so a save needs nothing new, and an old town that gets through its winters never sees the card. It uses the queue of `SailingNotes`, closes by itself like the others, and shows once per autumn.

Its button opens the build tray at the farm, as a guide step does.

### D3: The reason on the house

In winter, `problemText` for food reads `problem.shortWinter` when `isWinterTheMainCause` is true for the house's island. Otherwise the farms are far too few in any season, and today's text stays. The new text takes the place of both "will leave" and "are leaving": the residents bar and the line with the time until they leave stand on the card already. The banner for a standing problem picks the text up by itself.

Winter takes half of the summer output, S / 2. What was already missing in summer is M − S. Winter is the larger part exactly when M ≤ 1.5 × S. People who leave make M smaller, so the text doesn't change while a town shrinks in winter.

- *Alternative: only when the same farms cover the summer (M ≤ S).* This was the first version. A town grows until its farms no longer quite feed it in summer, so the rule fails in most growing towns, and it can turn true halfway through a winter as people leave. Rejected.

The numbers come from the newcomer's run A2. People left in 19 of its winters. On the first day of winter, the first version held in 6 of them, and this one in all 19. This is worked out from the run's four saves and their season statistics, not replayed.

### D4: The ship's words

An accepted order by ship shows one of these lines instead of "Unload at their port":

1. A route of the player's already unloads the good in that town: "Your route brings %@ to %@." The planning is done, and the count of delivered goods says the rest.
2. A ship without a route exists: the line that says how to plan it.
3. Every ship has a route: the same line, then "Your ship is busy. A shipyard builds another."

The offer's card keeps the room of the longest of these lines, as it keeps the bar's, so accepting an order still moves no card. A phone in landscape is the exception: its short order card keeps no room, because only the first card is in view and the room would push its buttons out of it.

Where Orders is a line in the More menu, the texts say "under "Orders" in the menu". Where it has its own button, they say "under "Orders"".

### D5: Texts

| Key | English | German |
|---|---|---|
| `note.winter.title` | Winter is coming | Der Winter kommt |
| `note.winter.text.many` | Farms give half as much in winter. Your %1$lld farms will feed about %2$lld people, and you have %3$lld. Build more farms, or buy food now. | Im Winter geben Höfe nur die Hälfte. Deine %1$lld Höfe ernähren dann etwa %2$lld Leute, du hast %3$lld. Baue mehr Höfe oder kaufe jetzt Nahrung. |
| `note.winter.text.one` | Farms give half as much in winter. Your farm will feed about %1$lld people, and you have %2$lld. Build more farms, or buy food now. | Im Winter geben Höfe nur die Hälfte. Dein Hof ernährt dann etwa %1$lld Leute, du hast %2$lld. Baue mehr Höfe oder kaufe jetzt Nahrung. |
| `note.winter.text.none` | Farms give half as much in winter, and none of yours feeds the town yet. You have %lld people. Build farms with a road, or buy food now. | Im Winter geben Höfe nur die Hälfte, und noch ernährt keiner deine Stadt. Du hast %lld Leute. Baue Höfe mit Straße oder kaufe jetzt Nahrung. |
| `note.winter.button` | Build a farm | Hof bauen |
| `problem.shortWinter` | Short of food: farms give half in winter | Mangel an Nahrung: Im Winter geben Höfe nur die Hälfte |
| `banner.order.offered.text` | %1$@, %2$@. Pays %3$@ and %4$lld favour. %5$@ | %1$@, %2$@. Lohn: %3$@ und %4$lld Gunst. %5$@ |
| `banner.order.offered.text.byShip` | %1$@, %2$@. Your own ship has to bring it. Pays %3$@ and %4$lld favour. %5$@ | %1$@, %2$@. Dein eigenes Schiff muss die Ware bringen. Lohn: %3$@ und %4$lld Gunst. %5$@ |
| `orders.acceptUnder.menu` | Accept it under "Orders" in the menu %@. | %@ unter „Aufträge“ im Menü annehmen. |
| `orders.acceptUnder.button` | Accept it under "Orders" %@. | %@ unter „Aufträge“ annehmen. |
| `orders.before.spring` | before spring | Vor dem Frühling |
| `orders.before.summer` | before summer | Vor dem Sommer |
| `orders.before.autumn` | before autumn | Vor dem Herbst |
| `orders.before.winter` | before winter | Vor dem Winter |
| `orders.offerEnds.byShip` | With your own ship to %1$@. Offer ends with %2$@ | Mit deinem eigenen Schiff nach %1$@. Angebot gilt bis Ende %2$@ |
| `orders.planRoute` | Plan a route under "Ships & islands": load %1$@ in your port, unload it in %2$@. | Plane eine Route unter „Schiffe & Inseln“: %1$@ in deinem Hafen laden, in %2$@ entladen. |
| `orders.shipBusy` | Your ship is busy. A shipyard builds another. | Dein Schiff ist unterwegs. Eine Werft baut ein weiteres. |
| `orders.routeSet` | Your route brings %1$@ to %2$@. | Deine Route bringt %1$@ nach %2$@. |

German says "die Ware" in the banner, because "sie" and "es" would depend on the good. The crown's banner ends with the same `orders.acceptUnder` texts. They name the season at whose start the offer lapses (#766). The phrase has a key of its own, because the string check forbids an article before a placeholder. `orders.unloadAtPort` goes.

With more than one ship and all of them busy, "Your ship is busy" reads "All your ships are busy" / „Alle deine Schiffe sind unterwegs“ (`orders.shipsBusy`).

## Determinism

The forecast reads the world and changes nothing.

## Risks / Trade-offs

- [A town that is a little short in summer too reads only about winter while winter lasts] → in every other season it reads today's text.
- [The sum on the card is wrong for a town with many speed-ups] → "about", and the card stays away when the stores cover the winter.
- [The card comes a minute before winter at normal speed, and a farm takes 25 ticks to build] → enough for several farms, and half a minute at double speed.
- [Longer order texts on a small iPhone] → they wrap, and the board scrolls.
