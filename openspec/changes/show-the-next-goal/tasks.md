Each section is one PR. "D" numbers point to `design.md`. Build this change last, after `offer-the-road-while-building` and `explain-winter-and-ship-orders`: a player who loses half the town every winter can't reach this goal.

## 1. M1a — The goal and its ticks in CityCore (about 120 lines)

- [x] 1.1 Look at the canvas for comments of the owner. A comment overrides the approval.
- [x] 1.2 Tests-first: turn the scenarios on which goal, its rows, ticks and old saves into failing tests of the query, with a save from before statistics and one in the last age.
- [x] 1.3 Implement to green: which goal (D2), its rows from the house's own list (D3), and the ticks (D4, D5).
- [x] 1.4 Verify that the query changes nothing, that a save is written as before, and that the determinism gate is unchanged. No balance checks: nothing in the simulation changes.

## 1b. M1b — The model in CityUI

- [ ] 1b.1 Tests-first: turn the scenarios on a tick that stays for the session, on First steps before the goal and on the goal's count into failing tests of a model without a view.
- [ ] 1b.2 Implement to green: the model over `World.nextGoal()`, ticks held for the session (D4), and no card in chapters or scenarios with goals of their own (D1).

## 2. M2 — The card (about 200 lines)

- [ ] 2.1 Tests-first: turn the scenarios on the place, taps, hiding and chapters into failing tests.
- [ ] 2.2 Implement to green: the third kind of guide card (D1), its capsule, the taps (D3) and the More menu.
- [ ] 2.3 Add the texts of D7 for the three cultures' names, and change the text for finished First steps. Verify: `make l10n-check` passes, and card and capsule show every text whole in English and German on iPhone SE, 375 points, landscape, and at the largest text size.
- [ ] 2.4 Verify on iPad, Mac and Apple TV: the card stands where First steps stood, keeps clear of the callout, and the remote reaches each row.
- [ ] 2.5 `design/web`: add `NextGoalCard` with previews for open, all ticked and the next age, in English and German, and show it in `GameScreen`. Verify: `npm run typecheck` and `npm run build` pass. Name them in the PR's `## Design system`.

## 3. M3 — The first merchants (about 120 lines)

- [ ] 3.1 Tests-first: turn the scenarios of the note into failing tests, with the one that loading shows none.
- [ ] 3.2 Implement to green: the note in the queue of note cards (D6), and the next age after it.
- [ ] 3.3 In the open changes `add-reason-to-sail` and `keep-first-steps`, bring the requirements on the guide's place and the finished steps in step.
- [ ] 3.4 `design/web`: `SailingNote` gets the note for the first merchants. Verify as in 2.5.
- [ ] 3.5 Refactor under a green bar, and verify `make test-scenarios` is clean for this change.

**Acceptance, in the simulator:** on a 375-point iPhone, finish First steps, tap every row before and after its research, let a first house move up, and read the note and the next goal. Load an old town with merchants and one without. In English and German, with before and after shots.

## 4. What a playtest must confirm

A newcomer, on a small iPhone, without being told about this change:

- [ ] 4.1 After First steps, the player can say what the next goal is and names one step toward it.
- [ ] 4.2 The player starts a research or a chain because of the card. Write down which row they tap first.
- [ ] 4.3 Write down the minute of the first merchants, or how many rows are ticked after one hour.
- [ ] 4.4 The card does not get in the way: ask, and note how often it is folded or hidden.
- [ ] 4.5 A returning player loads an old town and says whether the ticks match what the town has.
