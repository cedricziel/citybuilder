Two PRs, one after the other. Read `design.md` first; "D" numbers point there.

## 1. PR 1: CityCore

Changed: `Building.swift`, `Command.swift`, the command's handler, `World+Signatures.swift`, `Systems.swift`, `World+Supply.swift`, `World+HomeRoutes.swift`. Estimate: 80 lines in `Sources`, 180 in tests. Until PR 2 is in, a yard on `main` stops after one ship and only the command can order the next, so both go into the same release.

- [ ] 1.1 Tests first: every scenario of `port-and-shipyard` in this change as a failing test. In `ShipManifestTests` and `PortAndShipyardTests`, adapt the tests that expect a second ship without an order. Verify: they fail for the missing behaviour, and the PR lists each expectation that changed and why.
- [ ] 1.2 `awaitsShipOrder` with a default when decoding, set at the launch (D2, D6). Verify: a save written before the change loads, and its yard launches one ship and stops.
- [ ] 1.3 `orderShip(EntityID, Bool)`: only the player's operational shipyard; anything else changes nothing (D2, D5). Verify: a save round trip with the command waiting keeps it.
- [ ] 1.4 `activeRecipe(of:)` returns nothing while a yard awaits an order. Verify: no porter starts for it, it has no issue, and it is not in the statistics.
- [ ] 1.5 The supply target of a shipyard is one recipe (D4). Verify: a sawmill still fills to twice its recipe.
- [ ] 1.6 A query for the shipyard the callout leads to (D10).
- [ ] 1.7 Run the whole suite and the determinism tests. Verify: every changed line in CityCore is run by a test, and no balance expectation changed.

## 2. PR 2: the card, the callout and the slipway

Changed: `InspectorView.swift`, `InspectorCallout.swift`, `InspectorSignatureLines.swift` or a new `InspectorShipyard.swift`, `PortHomeSection.swift`, `GameSession+HomeRoutes.swift`, `SnapshotReconciliation.swift`, `SceneNodeFactories.swift`, the texts and `design/web`. Estimate: 200 lines in `Sources`, 200 in tests, 60 in `design/web`.

| Key | English | German |
|---|---|---|
| `shipyard.order` | Order a ship | Schiff bestellen |
| no new key: the recipe's goods through `PortHomeSection.amount` | 20 wood, 10 planks | 20 Holz, 10 Bretter |
| `shipyard.cancel` | Cancel the order | Bestellung stornieren |
| `shipyard.none` | No ship on order | Kein Schiff bestellt |
| `shipyard.ordered` | Ship on order | Schiff bestellt |
| `shipyard.readyIn` | Ship ready in %@ | Schiff fertig in %@ |
| `market.block.gameOver` (as today) | The game is over | Das Spiel ist vorbei |
| `home.showYard` | Show me the shipyard | Werft zeigen |
| `home.busy.yard` | Your ship is busy with the %1$@ from %2$@. Order another one at your shipyard. | Dein Schiff holt gerade %1$@ aus %2$@. Bestelle ein weiteres in deiner Werft. |
| `home.busy.ordered` | Your ship is busy with the %1$@ from %2$@. Another one is on order at your shipyard. | Dein Schiff holt gerade %1$@ aus %2$@. Ein weiteres ist in deiner Werft bestellt. |
| `home.allBusy.yard` | All ships are busy. Order another one at your shipyard. | Alle Schiffe sind beschäftigt. Bestelle ein weiteres in deiner Werft. |
| `home.allBusy.ordered` | All ships are busy. Another one is on order at your shipyard. | Alle Schiffe sind beschäftigt. Ein weiteres ist in deiner Werft bestellt. |
| `home.noShip.yard` | You have no ship yet. Order one at your shipyard. | Du hast noch kein Schiff. Bestelle eins in deiner Werft. |
| `home.noShip.ordered` | You have no ship yet. One is on order at your shipyard. | Du hast noch kein Schiff. Eins ist in deiner Werft bestellt. |

- [ ] 2.1 Tests first: every scenario of `platform-shells` and `rendering-2_5d` in this change as a failing test.
- [ ] 2.2 The line and the button (D9), in the styles of `MarketButton` and `PortButtonStyle(isPrimary: false)`, at least 44 points high. The cost is built from the recipe. A waiting command counts as done. VoiceOver reads the button as "Order a ship, 20 wood, 10 planks". The recipe row above has an arrow that leads to nothing, and VoiceOver reads it without a product: let both name a ship.
- [ ] 2.3 The callout (D10). The cached answer of the callout must also depend on the yard's order.
- [ ] 2.4 The slipway at rest (D11): the flag joins the sprite's key, so an order swaps the picture.
- [ ] 2.5 The texts. Verify: `make l10n-check` passes.
- [ ] 2.6 In `add-reason-to-sail`, "A port leads past what stands in the way": add "and no shipyard" to the case without a free ship. Its scenarios stay.
- [ ] 2.7 `design/web`: `Inspector` gets the shipyard's line and button, with a preview for each state, and the port preview with "Show me the shipyard". Verify: `npm run typecheck` and `npm run build` in `design/web` pass.
- [ ] 2.8 In the simulator, English and German, 402 by 874 and 375 by 667, iPad and Apple TV: place a shipyard, wait for its ship, order a second one, cancel it, and order again. Verify: one ship per order, nothing cut off, and the slipway is empty in between. Update the `verify` skill with these steps.
