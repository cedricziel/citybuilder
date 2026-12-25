Each section is one PR. "D" numbers point to `design.md`. Build after `join-roads-as-drawn`, so its balance numbers are the baseline.

## 1. M1 — Core: waiting sites draw on the stores, first (about 150 lines)

- [ ] 1.1 Tests-first: turn the scenarios of the three `buildings-and-construction` requirements into failing tests. Verify: they fail because the site stays at 0.
- [ ] 1.2 Record the numbers of 1.5 on `main` before changing anything.
- [ ] 1.3 Implement to green: `serveWaitingSites` (D1, D2), and `findWaitingSiteOnIsland` takes the oldest site instead of the closest (D2).
- [ ] 1.4 Test undo and demolition of a site that drew goods, and the ledger: materials count as used by construction once, when the building is finished.
- [ ] 1.5 Balance checks, before and after in the PR:
  - the determinism gate; move the fingerprint baselines and say why;
  - `SolvencyTests`: guided Hard start 0 of 20 bankruptcies and at least 25 residents; early solvency with the market;
  - `RivalViabilityTests` and `IslandGameSweepTests`: within their bounds, for the rule applies to rivals (D4);
  - `MidGamePacingTests`: Renaissance count and bankruptcies per building order;
  - `OrdersSweepTests`, because sites now take goods an order may need.
  A new bankruptcy in the guided start, or a count outside a test's bounds, stops the PR and goes back to the orchestrator with the numbers.
- [ ] 1.6 Refactor under a green bar, and verify `make test-scenarios` is clean for this milestone's requirements.

## 2. M2 — UI: the card and the bar say it (about 260 lines)

Option A is approved for card and bar. Look at the canvas for comments of the owner first; a comment overrides the approval. The texts are true only after PR 1.

- [ ] 2.1 Tests-first: turn the scenarios of the three `platform-shells` requirements into failing tests.
- [ ] 2.2 Implement to green: the lines and the sentence on the card, and `openMarket` for a good without a selected town center (D5).
- [ ] 2.3 Implement to green: the bar's line and the amber count (D6). Verify: cancel and confirm keep their frames.
- [ ] 2.4 In the open change `phone-thumb-bar`, bring "Placement bar on iPhone" in step: "0 of 6" is red only when the placement is refused.
- [ ] 2.5 Add the texts of D5 and D6. Verify: `make l10n-check` passes, and a test builds every site kind's card in English and German at 320 points without truncation.
- [ ] 2.6 `design/web`: `Inspector` gets the waiting lines, the sentence and the button; `PlacementBar` gets the waiting line. Verify: `npm run typecheck` and `npm run build` pass. Name both in the PR's `## Design system`.
- [ ] 2.7 Refactor under a green bar, and verify `make test-scenarios` is clean for this milestone's requirements.

**Acceptance, in the simulator:** on an iPhone in a town with a sawmill and no planks, place a house at "0 of 4", read its card, demolish the sawmill, tap "To the market", buy 4 planks and watch the house being built. In English and German, with before and after shots.
