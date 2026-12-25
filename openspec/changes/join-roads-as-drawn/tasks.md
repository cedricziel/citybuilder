Each section is one PR. Neither depends on the other. "D" numbers point to `design.md`.

## 1. M1 — Core: any road beside a building counts (about 150 lines)

- [ ] 1.1 Tests-first: turn the scenarios of "A building uses any road beside it" and "Every road beside a producer counts as its road" into failing tests. Both layouts are in the spec: the small one was run on 0.2.21's code and gave `noRouteToStorage` and 0 of 10 planks delivered; the playtest's comes from the tiles in its save. For the second, the road from `(108, 164)` runs `(109, 164)`, `(109, 165)`, `(110, 165)`, `(110, 166)`, `(111, 166)`, `(111, 167)`, `(112, 167)`, `(113, 167)`, `(113, 168)`, `(113, 169)`, `(114, 169)`, `(115, 169)`, `(116, 169)` to `(116, 173)`, then `(117, 173)` beside the town center at `(118, 174)`; shift it all to fit a fixture. Verify: they fail with `noRouteToStorage` and no planks delivered.
- [ ] 1.2 Test that `adjacentRoads` and `anyAdjacentRoad` agree on the first tile for every footprint size in the catalog (D2).
- [ ] 1.3 Implement to green: `servingRoad`, building issues, producers, supply, site delivery and nearest buffer (D1).
- [ ] 1.4 Implement to green: fire, orders, home routes and caravans, each with one test of a stub on the first side.
- [ ] 1.5 Balance checks, because goods can now move where they were stuck: the determinism gate and fingerprint baselines, `SolvencyTests` (0 of 20 bankruptcies for the guided start), `RivalViabilityTests` and `MidGamePacingTests`. Put the before and after numbers in the PR.
- [ ] 1.6 Refactor under a green bar, and verify `make test-scenarios` is clean for this milestone's requirements.

## 2. M2 — UI: a drag stays joined (about 130 lines)

- [x] 2.1 Tests-first: turn the scenarios of "A road drag stays joined" and "A stopped road drag says why" into failing tests against `GameSession`, without a scene.
- [x] 2.2 Implement to green: the stroke type and `handleDrag` (D3). Verify: the undo pill still counts one step, and demolish drags are unchanged.
- [x] 2.3 Check the Apple TV remote's painting, which also calls the session: it either gains the same rule or is named in the PR as untouched.
- [x] 2.4 `design/web`: no component changes. Say "none" in the PR with that reason.
- [x] 2.5 Refactor under a green bar, and verify `make test-scenarios` is clean for this milestone's requirements.
