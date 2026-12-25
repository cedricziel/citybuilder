Build `join-roads-as-drawn` first: until then a joined building can still show the notice, and this view would have no gap to show. Each section is one PR. "D" numbers point to `design.md`.

## 1. M1 — Core: find the missing link (about 250 lines)

- [x] 1.1 Tests-first: turn the scenarios of the three `road-network` requirements into failing tests.
- [x] 1.2 Implement to green: `World+RoadGap.swift` (D1). Verify: `buildingIssues` and the tick are untouched, so no balance check is needed; the determinism gate passes unchanged.
- [x] 1.3 Tests-first, then implement to green: "A port cut off from the town reports it" (D1a). Verify: no test colony and no PlayerBot run changes its result, because the report is read by the UI only.
- [x] 1.4 Test the search time on the largest map with the longest allowed gap (target under 5 ms; the test fails above 10 ms in release, 250 ms in debug).
- [x] 1.5 Refactor under a green bar, and verify `make test-scenarios` is clean for this milestone's requirements.

## 2. M2 — UI: "Show me" and the gap view (about 380 lines)

Option A is approved. Look at the canvas for comments of the owner first; a comment overrides the approval.

- [ ] 2.1 Tests-first: turn the scenarios of the four `platform-shells` requirements into failing tests.
- [ ] 2.2 Implement to green: the button on the notice and `PendingRoadGap` (D2, D3).
- [ ] 2.3 Implement to green: the overlay layer and the camera (D4).
- [ ] 2.4 Add the texts of D5 in both languages. Verify: `make l10n-check` passes, and a test lays out the bar in German at 375 points without truncation.
- [ ] 2.5 `design/web`: `Inspector` gets the notice's button, `PlacementBar` the gap states, `GameScreen` a preview with the overlay. Verify: `npm run typecheck` and `npm run build` pass. Name the three in the PR's `## Design system`.
- [ ] 2.6 Refactor under a green bar, and verify `make test-scenarios` is clean for this milestone's requirements.

**Acceptance, in the simulator:** on an iPhone, build a sawmill with a road that stops 2 tiles short behind a watchtower, at night in winter. From its card, reach a working sawmill in two taps, in English and in German. Then open the gap view of a port on its own road, and of a sawmill with a house in the way. Put before and after shots in the PR, one of them in snow at night.
