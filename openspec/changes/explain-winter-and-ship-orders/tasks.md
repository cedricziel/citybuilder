Each section is one PR. "D" numbers point to `design.md`. Build this change second, after `offer-the-road-while-building`: a farm without a road is the more common reason for hunger, and that change names it.

## 1. M1 — Core: the winter forecast (about 90 lines)

- [x] 1.1 Tests-first: turn the scenarios of `goods-and-production` into failing tests, and test that 1 farm feeds 2 people, 2 feed 5 and 3 feed 7.
- [x] 1.2 Implement to green (D1), from the farm's recipe, the season's length and the houses' own consumption.
- [x] 1.3 Verify the determinism gate is unchanged. No balance checks: nothing in the simulation changes.

## 2. M2 — UI: winter and the ship's words (about 220 lines)

- [x] 2.1 Look at the canvas for comments of the owner. A comment overrides the approval.
- [x] 2.2 Tests-first: turn the scenarios of `platform-shells` into failing tests.
- [x] 2.3 Implement to green: the winter card in the queue of note cards (D2), and the reason on the house (D3).
- [x] 2.4 The offer banners (`banner.order.offered.text*`, `orders.acceptUnder.*`, `orders.before.*`) are already built, in the PR for #766, to be merged after 0.3. Implement to green: the other order texts, the three lines of an accepted order, and the kept room on the offer (D4).
- [x] 2.5 Search both languages for "board" and "Auftragstafel", and take them out of every text a player reads.
- [x] 2.6 In the open change `add-orders`, bring "Order board" and its scenario "A neighbour's offer says that it goes by ship" in step.
- [x] 2.7 Add the texts of D5, with "All your ships are busy". Verify: `make l10n-check` passes, and card, banner and order show every text whole in English and German at 320 and 375 points, and at the largest text size. Limit: a Mac does not grow fonts, so at the largest text the order and reason lines have no rendering at 320 points.
- [x] 2.8 `design/web`: `SailingNote` gets the winter card, `Inspector` the winter reason, `OrdersBoard` the three lines, `SessionBanner` the new order text, with previews in English and German. Verify: `npm run typecheck` and `npm run build` pass. Name them in the PR's `## Design system`.
- [x] 2.9 Refactor under a green bar, and verify `make test-scenarios` is clean for this change.

**Acceptance, in the simulator:** on a 375-point iPhone, start a town at the end of summer with 3 farms on the road, 18 people in three houses of 6, and no food in store. Read the card in autumn and tap its button without building. Read the winter reason on a hungry house in winter, check that it stays while people leave, and read today's text again in spring if the house is still short. Accept a neighbour's order with the ship on the home route, then with a free ship, then with a route to that town. In English and German, with before and after shots.

## 3. What a playtest must confirm

A newcomer, on a small iPhone, first hour, without being told about this change:

- [ ] 3.1 After the first winter with people, the player can say why food ran short.
- [ ] 3.2 The player builds farms or buys food in autumn, or says why not. Write down the residents at the end of each autumn and winter, to compare with 30 and 13 in run A2.
- [ ] 3.3 The player can say who has to deliver an order "with your own ship". Delivering one is not required.
- [ ] 3.4 The player finds the Orders screen from a banner without searching.
