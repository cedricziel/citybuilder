One PR. "D" numbers point to `design.md`. Start when #693 is on `main`.

## 1. M1 — UI: the planner asks for goods (about 200 lines)

Option A is approved. Look at the canvas for comments of the owner first; a comment overrides the approval.

- [x] 1.1 Tests-first: turn the new scenarios of the `platform-shells` and `rendering-2_5d` deltas into failing tests. The scenarios that only moved keep their tests. The tests for "Commit leaves route mode" and "Commit issues CreateRoute command" commit without goods today: give them goods.
- [x] 1.2 Implement to green: `noGoods` in `CommitRejection`, and the message (D5, D6). Verify: the order of the checks is tested with a route that has a red leg and no goods.
- [x] 1.3 Implement to green: the short line for an action (D2) and the port's name (D8). Verify: tested in English and German, with 1 and 20 of a good.
- [x] 1.4 Implement to green: the rows in a file of their own, with the "Goods" button, scrolling and VoiceOver (D1, D3, D4, D7). Verify: the button's target is at least 44 points.
- [x] 1.5 Add the texts of D8. Verify: `make l10n-check` passes, and a test lays out the panel in German at 375 points. The largest text size is checked in the simulator, because the AppKit tests don't scale it.
- [x] 1.6 `design/web`: `RoutePlanner` gets the rows in place of the chips, with previews of the question, the goods and the refusal. Verify: `npm run typecheck` and `npm run build` pass. Name it in the PR's `## Design system`.
- [x] 1.7 Refactor under a green bar, and verify `make test-scenarios` is clean for this milestone's requirements.
- [ ] 1.8 The two acceptance steps below that nobody has done yet: assign a ship to the new route and see it load, and reach every "Goods" button with the Apple TV remote.

**Acceptance, in the simulator:** in an island game with a rival, start a route at the player's port and pick the rival's from "Ports". See the question, tap Commit and see the refusal. Set goods at both ports, commit, assign a ship and see it load. Before and after shots on a 375-point iPhone, in English and German; one shot in landscape with three ports, where the map must still take a tap. On Apple TV, reach every "Goods" button with the remote.
