One PR. "D" numbers point to `design.md`. It can be built before or after `building-sites-come-first`.

## 1. M1 — UI: the good's page (about 230 lines)

Option A is approved. Look at the canvas for comments of the owner first; a comment overrides the approval.

- [ ] 1.1 Tests-first: turn the scenarios of the three `platform-shells` requirements into failing tests, against a snapshot with a filled `StatisticsHistory`.
- [ ] 1.2 Implement to green: the page's model and view (D1, D2, D3).
- [ ] 1.3 Add the texts of D4. Verify: `make l10n-check` passes, and a test lays out the page in German at 375 points without truncation.
- [ ] 1.4 `design/web`: `StocksPanel` gets the page and a preview of it. Verify: `npm run typecheck` and `npm run build` pass. Name it in the PR's `## Design system`.
- [ ] 1.5 Refactor under a green bar, and verify `make test-scenarios` is clean for this milestone's requirements.

**Acceptance, in the simulator:** on an iPhone, let 3 houses use planks for two seasons, open Stocks, tap planks, and find the houses' figure in two taps. In English and German, with before and after shots.
