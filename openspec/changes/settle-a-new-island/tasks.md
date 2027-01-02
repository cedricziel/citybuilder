Each section is one PR, tests first. "D" numbers point to `design.md`. Sizes are estimates without tests. Build this change after the first-hour release and after `show-the-next-goal` (#759). Until section 6 the New Game dialog doesn't ask for islands to settle, so `main` always plays as before.

## 1. The islands (about 160 lines, CityCore)

- [x] 1.1 Look at the canvas for comments of the owner. A comment overrides the approval.
- [x] 1.2 Turn the scenarios of `world-terrain` and of "Islands that belong to nobody" and "Old games keep their islands" into failing tests. Pin the hashes of island games without islands to settle on `main` first. Use a save from before this change with a port on a third island.
- [x] 1.3 Implement to green: the two islands, the kept sites, islands without an owner, the rejection, and the first field of `IslandGame` with its default (D1, D2, D10).
- [x] 1.4 Verify: the determinism gate is unchanged for every other game, and the time per tick on seven islands is within 10% of five.

## 2. Old forest (about 120 lines, CityCore)

- [x] 2.1 Turn the scenarios of `forestry` into failing tests.
- [x] 2.2 Implement to green: the tiles growing back, with their default (D5).
- [x] 2.3 Verify: a hut with 14 trees in reach keeps its full pace for ten minutes.

## 3. Sending, calling back, landing (about 280 lines, CityCore)

- [x] 3.1 Turn the scenarios of "The offer and its price", "The voyage", "Nothing is lost before the landing" and "The landing" into failing tests.
- [x] 3.2 Implement to green: the numbers in the content, both commands, the voyage with its default, and the landing (D6, D7).
- [x] 3.3 Test the money by property: for 200 random orders of sending, calling back, saving and loading, the till changes only by the price of islands that were settled, besides taxes, upkeep and trade.

## 4. The sweep (about 200 lines, tests only)

- [x] 4.1 Teach the scripted player to settle, with the player's own commands (D9).
- [x] 4.2 Play every game of D9 and its twin at the starting prices. Then play the other prices on seeds 0 to 4.
- [x] 4.3 Send the table to the orchestrator: goals on Normal, the same numbers for Easy and Hard, gates, every map later than its twin, the minute of each purchase, the first wood home, and money from sold wood. **Stop here until the prices are decided.**
- [x] 4.4 Keep a short version in the tests: seed 0 to 4, small and growing, Normal and Hard. It runs in the weekly `rival-sweep`: a game takes about eight minutes in a debug build. Add the rest to `scripts/sweeps/README.md`.

## 5. Saving, offer and voyage (about 300 lines, CityUI)

- [x] 5.1 Turn the scenarios of the goal card, the offer, the voyage and the list into failing tests.
- [x] 5.2 Implement to green: the card's foot with its states up to "under way", the offer card, the voyage card, the rows in "Ships & islands" (D8).
- [x] 5.3 Add the texts of D11 in English and German. Verify: `make l10n-check` passes, and nothing is cut off on iPhone SE, 375 points, on iPhone SE on its side (667 by 375 points) and at the largest text size. There, tap the foot and "Siedler schicken" without scrolling first.
- [x] 5.4 `design/web`: `NextGoalCard` gets its foot, `IslandOfferCard` is new, with previews for saving, ready and too early in both languages. Verify: `npm run typecheck` and `npm run build` pass.

## 6. The landing, and switching it on (about 220 lines, CityUI)

- [x] 6.1 Turn the scenarios of the landing and "The line leads on after paying" into failing tests.
- [x] 6.2 Implement to green: the two notes, "Watch", and the last states of the line.
- [x] 6.3 The New Game dialog asks for islands to settle in every new island game. Its hint says so in one sentence, in both languages.
- [x] 6.4 `design/web`: `SailingNote` gets both notes, `GameScreen` shows them. Verify as in 5.4.
- [ ] 6.5 Verify on iPhone, iPad, Mac and Apple TV, with before and after shots in the PR.
- [x] 6.6 Refactor under a green bar, and verify `make test-scenarios` is clean for this change.

**Acceptance, in the simulator:** a new island game on Hard on a 375-point iPhone: save, open the offer too early, pay, call back, pay again, save and load on the way, watch the landing, build a port and a hut, bring the wood home. Then load a save from before this change. In English and German.

## 7. What a playtest must confirm

Five testers, one hour each, a new island game on Normal, without being told about this change. One more loads an old save.

- [ ] 7.1 After an hour the tester can say what they want next: 4 of 5.
- [ ] 7.2 Before paying, the tester can say what the island is good for: 4 of 5.
- [ ] 7.3 The tester settles an island in the first hour, and brings wood home. Write down the minute of each.
- [ ] 7.4 After paying, nobody feels poor or stuck. Ask what they could not build, and for how long.
- [ ] 7.5 Ask whether $10,000 felt cheap, right or dear, and whether the landing felt like a reward.
- [ ] 7.6 Note who calls the settlers back, why, and whether they trusted that the money returns.
- [ ] 7.7 The returning player says whether anything about their islands changed. The right answer is no.
