## 1. M1 — Words and look

- [ ] 1.1 Canvas board on "Citybuilder: a reason to sail": today's screens, the banner, the market's two lines and the count in Research, on a phone, in English and German; send the link to the orchestrator and wait for the go-ahead (design D1, D2, D3)

## 2. M2 — The simulation reports it (core PR)

- [ ] 2.1 Tests-first: the scenarios of `population-and-needs` and what the merchants drink in a season; confirm red
- [ ] 2.2 The event and the optional value in the island game's save (design D1)
- [ ] 2.3 What the player's merchants drink in a season, read-only (design D2)
- [ ] 2.4 The same ten island games end in the same world as before, apart from the new value
- [ ] 2.5 Refactor; `SCENARIO_COVERAGE_STRICT=1 make test-scenarios` for the scenarios of this milestone

## 3. M3 — The player reads it (UI PR)

- [ ] 3.1 Tests-first: the scenarios of `platform-shells`, and the words of all four cultures in English and German; confirm red
- [ ] 3.2 The banner as a fourth sailing note (design D1)
- [ ] 3.3 The market's two lines (design D2)
- [ ] 3.4 The count in Research (design D3)
- [ ] 3.5 `SailingNote`, `MarketSheet` and `ResearchPanel` in `design/web`
- [ ] 3.6 Refactor; `SCENARIO_COVERAGE_STRICT=1 make test-scenarios` with no uncovered scenario from this change; simulator shots of all three

## 4. M4 — Do players act on it?

- [ ] 4.1 Tests-first: write down before the playtest what counts as understood: the player says why the family fell back, and starts to sail within ten minutes
- [ ] 4.2 One playtest run that stays at home until the banner; if players read it and stay stuck, propose the import of 15 (design D4, Risks)
- [ ] 4.3 `make lint && make format`, `openspec validate say-why-beer-runs-out`
