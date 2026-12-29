Each section is one PR, tests first. "D" numbers point to `design.md`. Sizes are estimates without tests and art. Players see the first of it in section 5.

## 1. The rules (about 330 lines, CityCore and CityPersistence)

- [ ] 1.1 Look at the canvas for comments of the owner. A comment overrides the approval.
- [x] 1.2 Turn the scenarios of `decorations`, `forestry` and `persistence-save-load` into failing tests. Pin the determinism hashes and one save without decorations on `main` first.
- [x] 1.3 Move every place that asks `occupiedTiles[…] == nil` to `isTaken`, in a commit of its own that changes no result (D2).
- [x] 1.4 Implement to green: the eight pieces in the game data, its schema and its generator, the layer, both commands, the refund and the undo offer (D1, D3, D8, D9, D10).
- [x] 1.5 Test the money by property: after 200 random orders of placing, removing and undoing, the till has changed by exactly the price of the pieces that stand.
- [x] 1.6 Verify: hashes and the save without decorations are unchanged, 500 pieces cost at most 2% more CPU time per tick, and the save grows by less than 10 KB.

## 2. Art: tree, hedge, flower bed, paving (about 250 lines of recipes)

- [x] 2.1 Bring the study recipes of look B into IsoKit, with catalog briefs and names, in summer and winter. Leave looks A and C out.
- [x] 2.2 Paving without edge stones towards roads and the town center (D4).
- [x] 2.3 Verify: `make sprites-check` passes, and all 16 shapes of each joining piece meet without a gap on a composed patch, in summer and in snow.
- [x] 2.4 `design/web`: the sprites in `gen-sprites.mjs`.

## 3. Art: lamp, bench, statue, fountain (about 250 lines of recipes)

- [x] 3.1 The same for the other four: two directions for the bench, running water in 4 frames and ice in winter for the fountain, the light of the lamp.
- [x] 3.2 Verify as in 2.3, on grass and on paving, by day and by night.
- [x] 3.3 `design/web`: the sprites in `gen-sprites.mjs`.

## 4. On the map (about 300 lines, CityRender2D)

- [x] 4.1 Turn the scenarios of `rendering-2_5d`, except "The town enjoys its decorations" and "Decorations follow the culture", into failing tests.
- [x] 4.2 Implement to green: the pass over the layer, joining, draw order, winter, lamp light, the cobbled road beside paving with the paving under it (D4, D12). List both atlases in `project.yml`, and name the size of each app before and after.
- [x] 4.3 A debug launch flag for the town on the canvas and for a town with 500 pieces.
- [ ] 4.4 Verify: frame time and draw calls with and without 300 pieces on screen, on the baseline iPad. — DEFERRED (requires an iPad) if none is at hand; then measure in the simulator and say so. **Stop here if the limit of D12 breaks.** Measured so far off screen on macOS only (see the PR of section 4); the iPad is open.

## 5. The Decor section: the first one players see (about 350 lines, CityUI)

- [x] 5.1 Turn the scenarios of "The Decor section", "Room for Decor in the iPhone's bar", "Keys for the build controls", "One piece at a time", "One tap removes a piece" and "Undo for decorations" into failing tests.
- [x] 5.2 Implement to green: the section in tray, rail and drawer on every device, key 4 on the Mac, placing by tap, removing by tap and in the tile menu, the pill, the Mac's Edit menu and the hold on Apple TV.
- [x] 5.3 Texts in English and German (D13). Verify: `make l10n-check` passes, and no label is cut off at 375 points in portrait and at 667 by 375 points.
- [x] 5.4 `design/web`: `ThumbBar`, `BuildTray`, `BuildRail`, `BuildDrawer`, `UndoPill`, with previews in both languages. Verify: `npm run typecheck` and `npm run build` pass.
- [ ] 5.5 Verify on iPhone, iPad, Mac and Apple TV, with before and after shots in the PR.

**Acceptance, in the simulator:** a new game on a 375-point iPhone, in German: open Deko, place each piece, put a lamp on paving, undo a tree, remove the lamp and then the paving. The till is back at its first value. Save, load, and find every piece. Then load a save from before this change.

## 6. Rows and avenues (about 280 lines, CityUI)

- [x] 6.1 Turn the scenarios of "A row with one finger", "The row says what it costs" and "Removing a row" into failing tests.
- [x] 6.2 Implement to green: the row with its preview, both sides of a road, the filled square, the question, and Select at start and end on Apple TV.
- [x] 6.3 `design/web`: the label at the finger and the removal question. Verify as in 5.4.
- [ ] 6.4 Verify as in 5.5, with an avenue of 12 trees up to the temple.
- [x] 6.5 The release note, with the sentence about updating every device (D11). The text is in the body of PR #998.

## 7. The town answers (about 300 lines, CityRender2D and CityUI)

- [ ] 7.1 Turn the scenarios of "The town enjoys its decorations" and "The house card loves the street" into failing tests.
- [ ] 7.2 Art: a woman and a worker sitting, for both directions of the bench. They follow the approved walkers, so no new canvas.
- [ ] 7.3 Implement to green: strollers on paving, people at the fountain and on benches, the line on the house card (D14).
- [x] 7.4 `design/web`: the line on the house card. Verify as in 5.4.

## 8. The other three cultures (about 300 lines of recipes)

- [ ] 8.1 Turn the scenario of "Decorations follow the culture" into a failing test.
- [ ] 8.2 Tree, lamp, statue and fountain for Mediterranean, East Asian and Middle Eastern towns, in summer and winter, from the study recipes.
- [ ] 8.3 Implement to green, and verify each culture beside its own houses. The canvas shows them beside northern ones.
- [ ] 8.4 `design/web`: the sprites in `gen-sprites.mjs`.
- [ ] 8.5 Refactor under a green bar, and verify `make test-scenarios` is clean for this change.

## 9. What a playtest must confirm

Three testers with a town that has $5,000, after section 6.

- [ ] 9.1 Each finds Decor and plants an avenue without help. Write down how long it takes.
- [ ] 9.2 Nobody lays paving to connect a house. Whoever does understands the message.
- [ ] 9.3 Nobody thinks that decorations are needed. Ask what they are for.
- [ ] 9.4 Ask whether the money that came back was a surprise, and whether they tried more because of it.
