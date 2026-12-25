## Context

`applyPlace` calls `deductMaterialsPartial`, which draws from every store of the island at once, without a road. If the island falls short, the site becomes `.waitingForMaterials`. From then on only `spawnCarriersFromProducers` serves it, through `findWaitingSiteOnIsland`. `spawnSupplyCarriers` feeds workshops from the stores, `runPorterSystem` feeds houses. `materialShortfall` lets a building be placed short only if a producer of the good stands on the island.

## Goals / Non-Goals

**Goals:** a site finishes as soon as the town holds its materials; the player knows what it waits for; no new control.

**Non-Goals:** order among sites chosen by the player, a road requirement for sites, materials over the sea.

## Decisions

### D1: The same draw as placement, every tick

A step `serveWaitingSites` runs in `runCarrierSystem` after `advanceCarriers`, so arrivals of this tick count, and before anything is sent out. For each waiting site in entity order, it withdraws what is still missing, with the store order placement uses. What is already on its way to the site in a carrier counts as delivered, so nothing arrives twice. When the site has everything, it becomes `.actively` in the same tick and `constructionStarted` is emitted.

Placement already takes goods from the stores at once and without a road. The later draw does the same, so the player learns one rule.

- *Alternative: a carrier from store to site.* It looks better and needs a joined road, which is what newcomers fail at. A site would then wait for two reasons. Rejected for now; it can replace the draw later without a change to the player's rule.
- *Alternative: draw only when a good arrives.* It misses purchases, ship cargo and old saves. Rejected.

### D2: Sites before workshops and houses

A site needs a few units once. A workshop and a house need them for ever, so whoever comes after them never gets any.

The oldest site is served first and completely, good by good. Two sites never share a short good, so one of them finishes. A younger site still gets a good the older one no longer needs. "Oldest" is entity order, which is the order of placement.

Producers' carriers need the same rule. `findWaitingSiteOnIsland` picks the closest site today and ignores what is already on its way, so with two sites it would split the planks again. It changes to the first site in entity order that its road reaches and that still needs the good after inbound carriers. A site the producer's road doesn't reach is skipped; it is still first in line at the stores.

A site can delay a house's next planks by its own cost, 4 planks for a house. Houses have a grace of several intervals, so this alone does not make residents leave. The checks in `tasks.md` measure it.

### D3: Why no reserve and no pause

- *A reserve per good.* `keep-the-town-supplied` measured a wood reserve: a consumer-first town reached the Renaissance in 44 of 60 starts instead of 55 and went bankrupt in 11 instead of 1. It also needs a number a newcomer can't know. Rejected.
- *A pause per workshop.* It works, but the player has to notice, stop, and remember to start again. Rejected.

### D4: One rule for every owner

Rivals build by the same rule. Their towns wait for materials too, so they may grow a little faster. If `RivalViabilityTests` leave their bounds, the PR reports it before anyone narrows the rule to the player.

### D5: The card

Under the progress bar stands an amber line with the good's icon, one line per missing good. Below it, one sentence for the first missing good:

| Case | English | German |
|---|---|---|
| line (`site.waits`) | Waiting for %1$@: %2$lld of %3$lld | Wartet auf %1$@: %2$lld von %3$lld |
| made here, but every maker has stopped (`site.makerStopped`) | Made on this island, but the work has stopped. Check: %@. | Das wird auf dieser Insel hergestellt, aber die Arbeit steht still. Sieh nach: %@. |
| made here (`site.madeHere`) | Made on this island. The next delivery comes here first. | Das wird auf dieser Insel hergestellt. Die nächste Lieferung kommt zuerst hierher. |
| made here, an older site waits for it too (`site.olderFirst`) | Made on this island. An older building site is served first. | Das wird auf dieser Insel hergestellt. Eine ältere Baustelle ist zuerst dran. |
| not made here (`site.notMadeHere`) | Not made on this island. Buy some at the market, or build: %@. | Das wird auf dieser Insel nicht hergestellt. Kauf die Ware am Markt oder baue: %@. |
| not made here and no market on the island sells it (`site.notMadeHere.noMarket`) | Not made on this island. Build: %@. | Das wird auf dieser Insel nicht hergestellt. Baue: %@. |
| button (`site.toMarket`) | To the market | Zum Markt |

"Made here" means an operational producer of the good on the island (`producesGood`). The makers have stopped when every one of them reports `noRoad`, `noRouteToStorage` or `noTreesInReach`; `missingInputs` comes and goes, so it doesn't count. That case comes before the older site, names the oldest maker and keeps the market button. The building named is the first in catalog order that makes the good and is unlocked. The button shows only if the island has a town center whose market sells the good. It opens the market with that good first and open. The sentences put no article before a good or a building, so they fit all of them in German.

### D6: The bar

When a site is allowed but short, a line on top of the bar reads "You can start. It waits for 4 planks" ("Du kannst anfangen. Es wartet auf 4 Bretter", `placement.bar.waits`), amber with a clock, in the place of a refusal's reason. The number is what is missing. The count "0 of 4" turns amber. When the placement is refused, reason and count stay red as today. iPad, Mac and Apple TV show the same line in their cost view, in place of `tool.cost.waits`.

## Determinism

The step iterates sites in entity order, goods in catalog order and stores in placement's order. It uses no random numbers. The fingerprint baselines WILL move, because sites finish earlier; the PR records the new ones with the reason. A replay of the same commands stays equal to itself.

## Risks / Trade-offs

- [The economy moves] → the checks in `tasks.md` 1.5 decide. The change doesn't merge with a new bankruptcy in the guided start.
- [Many open sites drain the stores] → the total is bounded by their cost, which the player chose. The bar names it before the tap.
- [An undo] → after a site drew goods, its undo is no longer offered, as after a carrier's delivery today.
- [Sound] → a draw emits `materialsDeducted`. Check that a late draw plays no placement sound far from what the player looks at.
