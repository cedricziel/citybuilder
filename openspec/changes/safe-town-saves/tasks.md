# Tasks

One milestone is one PR, in this order. M3 to M9 follow the release. M6 needs M4 and M5. M6 and M9 can wait without holding up the others. Line counts are estimates.

"Checks" means `make lint`, the package tests and `openspec validate safe-town-saves --strict`.

## 1. M1 — Every game has its own save (PR A, `feat/town-ids`)

Scope and tests are in [`release-slice.md`](release-slice.md), "PR A". **This milestone removes the existing data-loss risk.**

- [ ] 1.1 Tests-first: the acceptance tests listed for PR A; confirm red
- [ ] 1.2 A1 to A6 as specified, with the `design/web` counterparts
- [ ] 1.3 Refactor under a green bar
- [ ] 1.4 Verify `make test-scenarios` is clean for this milestone's scenarios

## 2. M2 — Safe autosave (PR B, #442)

Scope and tests are in [`release-slice.md`](release-slice.md), "PR B". Never merge it before M1.

- [ ] 2.1 Tests-first: the acceptance tests listed for PR B; confirm red
- [ ] 2.2 B1 to B11 as specified, on top of M1 with merge commits
- [ ] 2.3 Checks 1 to 7 in the running app
- [ ] 2.4 Refactor under a green bar
- [ ] 2.5 Verify `make test-scenarios` is clean for this milestone's scenarios

## 3. M3 — Tell the player (about 350 lines)

- [x] 3.1 Tests-first: "Loading a backup is reported" and "A failed save on quitting is shown"; add the `scenario:` names that M1 and M2 left out; confirm red
- [x] 3.2 Add the backup banner and the failed-save question to the canvas, and get them approved
- [x] 3.3 `SaveStore.load` returns the world and its source (D4); keep the damaged file
- [x] 3.4 Show the banner after opening from Continue or Your Towns; English and German
- [x] 3.5 Quit to Title asks when its save fails (D5), in all three shells (shipped with M2)
- [x] 3.6 `design/web`: the banner and the question in `PauseMenu`
- [x] 3.7 Refactor under a green bar
- [ ] 3.8 Verify `make test-scenarios` is clean for this milestone's scenarios

## 4. M4 — Names and scenarios (three PRs, under 500 lines of code each)

- [x] 4.1 Tests-first: "Town details are rebuilt from the save", "Towns have names", "Towns show where they came from"; confirm red
- [x] 4.2 First PR: `TownInfo` and its files in `saves/info/`, the size and date check, rebuild from the save, the name list (D6)
- [x] 4.3 First PR: pass a scenario from New Game; a chapter is read from the world
- [x] 4.4 Second PR: names, numbering of replayed chapters, sections, Won and Lost, goals and the update message in Your Towns; the name under Continue without blocking the title; the name on the backup card; English and German; `design/web` `SavedTowns`, `TitleScreen` and `SessionBanner`
- [x] 4.5 Third PR: the rename dialog on the canvas first; then rename from the row's menu (long press on Apple TV), at most 24 characters, an empty name bringing the original back; `design/web`
- [x] 4.6 Refactor under a green bar
- [x] 4.7 Verify `make test-scenarios` is clean for this milestone's scenarios

## 5. M5 — Delete a town (about 300 lines)

- [x] 5.1 Tests-first: "Deleting a town is confirmed and complete", on real files, with a writer that fails at each step; confirm red
- [x] 5.2 `SaveStore.retire` and `delete` in the order of D7
- [x] 5.3 Delete in the row's menu with the confirmation; hide it on Apple TV until M8; English and German
- [x] 5.4 `design/web`: the confirmation in `SavedTowns`
- [x] 5.5 Refactor under a green bar
- [x] 5.6 Verify `make test-scenarios` is clean for this milestone's scenarios

## 6. M6 — Earlier saves (about 450 lines)

- [x] 6.1 Tests-first: "Earlier saves are kept" and "An earlier save opens as a new town", with a test clock; confirm red
- [x] 6.2 Checkpoints and the session start in `saves/earlier/<UUID>/` (D8)
- [x] 6.3 Deleting a town removes them; extend the M5 tests
- [x] 6.4 Offer earlier saves for a town whose save and backup are both damaged
- [x] 6.5 The earlier-saves list; English and German; `design/web` `SavedTowns`
- [x] 6.6 Refactor under a green bar
- [x] 6.7 Verify `make test-scenarios` is clean for this milestone's scenarios

## 7. M7 — Safe sync on Apple TV (two PRs, about 450 lines each)

Needs M5 for `retire`, and M4 for names.

- [x] 7.1 Tests-first: "A conflict keeps both towns", "Names and deletions sync" and "Sync never silently destroys data", with a fake database and two sync actors; confirm red
- [x] 7.2 First PR: `TVSaveSync` writes through the store; compare digests; the table in D10; the derived ID; the move during play
- [x] 7.3 First PR: remove the conflict prompt; add the "both kept" banner to the canvas and get it approved; `design/web`
- [x] 7.4 Second PR: the new record fields, renames, deletion markers and pending deletions (D11); update `CloudKitSchema.md` and note it on #68
- [x] 7.5 Update the `icloud-sync` delta in `add-tvos-port`, which still says last write wins
- [x] 7.6 Refactor under a green bar
- [x] 7.7 Verify `make test-scenarios` is clean for this milestone's scenarios
- [ ] 7.8 Two Apple TVs on one account: switch, play both offline, delete on one. Against the real server: a town played again after its deletion loses the marker, a marker keeps no save, and a town given its original name back loses its old name on the other one — DEFERRED (requires two Apple TVs and an iCloud account)

## 8. M8 — Autosave on Apple TV (about 250 lines)

Never merge it before M7.

- [ ] 8.1 Tests-first: "Apple TV limits autosave uploads", with a test clock; confirm red
- [ ] 8.2 Turn on the TV hub; limit uploads; ask for background time on leaving the foreground (D12)
- [ ] 8.3 Show Delete on Apple TV
- [ ] 8.4 Update "every save uploads as soon as it is written" in `add-tvos-port`
- [ ] 8.5 Refactor under a green bar
- [ ] 8.6 Verify `make test-scenarios` is clean for this milestone's scenarios
- [ ] 8.7 Check that the upload finishes after pressing the TV button, and that five minutes is a good interval — DEFERRED (requires Apple TV hardware and an iCloud account)

## 9. M9 — Split view on iPad and Mac (about 400 lines)

- [ ] 9.1 Tests-first: the selection survives a rename and a new save, and moves to the next town after a deletion; confirm red
- [ ] 9.2 The list with details and a map header, as on the canvas (Option A); one column in narrow windows
- [ ] 9.3 `design/web`: the wide `SavedTowns`
- [ ] 9.4 Refactor under a green bar
- [ ] 9.5 Verify `make test-scenarios` is clean for this milestone's scenarios
