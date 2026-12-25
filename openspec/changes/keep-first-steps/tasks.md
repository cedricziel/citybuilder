One PR. "D" numbers point to `design.md`. It depends on nothing else here.

## 1. M1 — UI: fold, hide, show, done (about 200 lines)

Option A is approved. Look at the canvas for comments of the owner first; a comment overrides the approval.

- [x] 1.1 Tests-first: turn the new scenarios of the `platform-shells` delta into failing tests. The scenarios that only moved keep their tests.
- [x] 1.2 Implement to green: the arrow, the capsule on every device, its 44-point target, and the fold's motion toward it (D1). Verify: the motion's target and durations are tested through `PanelMotion`, with and without Reduce Motion.
- [x] 1.3 Implement to green: the menu entry, the device setting, and the two states (D2, D3). Verify: the UI tests' launch flag still hides the guide and leaves the setting alone.
- [x] 1.4 Implement to green: the banner (D4) and the sailing card (D5). In the open change `add-reason-to-sail`, bring "Sailing steps" in step.
- [x] 1.5 In the open change `phone-thumb-bar`, check "First steps and orders yield to iPhone panels" against the arrow.
- [x] 1.6 Add and delete the texts of D6. Verify: `make l10n-check` passes, and a test builds the menu in German without truncation.
- [x] 1.7 `design/web`: `FirstStepsCard` and `SailingSteps` get the arrow, `GameScreen` shows the folded guide. Verify: `npm run typecheck` and `npm run build` pass. Name them in the PR's `## Design system`.
- [ ] 1.8 Refactor under a green bar, and verify `make test-scenarios` is clean for this milestone's requirements.

**Acceptance, in the simulator:** on an iPhone in a new game, fold the card, open it, hide it from the menu, restart the app, show it again. In English and German, with before and after shots. Record the first fold, or take a shot halfway through it. On an iPad, fold and open the card.
