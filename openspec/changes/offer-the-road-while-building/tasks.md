Each section is one PR. "D" numbers point to `design.md`. Build this change first of the three for the release after 0.3.

## 0. Before you start

- [x] 0.1 Check that the road search fix of D1 is on `main`: a garden one tile from a port without a road gets a way to the port, not to the town center. Stop and tell the orchestrator if it is not.
- [x] 0.2 Check that #754 is closed, or fix it in M1 with a test that a forester without a road has no icon and no notice.
- [x] 0.3 Look at the canvas for comments of the owner. A comment overrides the approval.

## 1. M1 — Core: does this place have a road (about 80 lines)

- [x] 1.1 Tests-first: `roadAccess(for:at:)` for no road, a cut-off road, a joined road, a road to the port only, a house without a market hub, and a forester. Verify: for each, build the kind there, run it to operational, and compare with its real issue. The two must agree.
- [x] 1.2 Implement to green (D2). The notice, the icon and the query read one list of kinds that need a road.
- [x] 1.3 Test that 100 calls at 100 places add no entry to the road graph's search store.
- [ ] 1.4 Verify the determinism gate is unchanged. No balance checks: nothing in the simulation changes.

## 2. M2 — UI: the line, the offer and the note (about 250 lines)

- [x] 2.1 Tests-first: turn the scenarios into failing tests. Count searches with `roadGapSearches`.
- [x] 2.2 Implement to green: the bar's road line (D3). Verify: cancel and confirm keep their frames with no, one and two lines.
- [x] 2.3 Implement to green: the view after the check mark, and the flag its cross sets (D4).
- [x] 2.4 Implement to green: the note card, and `noteBuildingProblems` without road problems (D5).
- [x] 2.5 The tool strip's hint on iPad, Mac and Apple TV.
- [x] 2.6 "Build a farm" counts a farm only with a road beside it. In the open change `keep-first-steps`, bring "The five first steps" and its farm scenario in step, and add a scenario for a farm without a road.
- [x] 2.7 Add the texts of D6. Verify: `make l10n-check` passes, and the bar with both lines and the note card show every text whole in English and German at 320 and 375 points, and at the largest text size.
- [x] 2.8 VoiceOver: the bar's element reads the road line after the materials; the offered view reads "Next: its road" first.
- [x] 2.9 `design/web`: `PlacementBar` gets the road line and the line "Next: its road", `ToolStrip` the road hint, `SailingNote` the idle building, each with a preview in English and German. Verify: `npm run typecheck` and `npm run build` pass. Name them in the PR's `## Design system`.
- [x] 2.10 Refactor under a green bar, and verify `make test-scenarios` is clean for this change.

- [x] **Acceptance, in the simulator:** on a 375-point iPhone in a new game, place a farm away from the road, read the line, build, and lay the offered road. Then place 3 houses, refuse the first road, and wait a season. In English and German, with before and after shots.

## 3. What a playtest must confirm

A newcomer, on a small iPhone, first hour, without being told about this change:

- [ ] 3.1 No building of the player's stands without a road for more than 2 minutes unless the player chose so. In run A2 it was 14 minutes for a farm and 7 for a fire watch.
- [ ] 3.2 Asked afterwards, the player can say why a building needs a road.
- [ ] 3.3 The player does not call the offered road annoying or wrong. Write down every cross and what the player wanted instead.
- [ ] 3.4 On the colony, the way offered for a garden leads to the port.
