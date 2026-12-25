## 1. M1 — Words and look

- [x] 1.1 Canvas page "Out of beer" on "Citybuilder: a reason to sail": today's screens and three options, on a phone, in English and German. Option B approved on 2026-12-25 (design D1, D2, D3)

## 2. M2 — The simulation reports it (core PR, on #687 and #689)

- [ ] 2.1 Tests-first: the scenarios of `population-and-needs`; confirm red
- [ ] 2.2 The event and the optional value in the island game's save (design D1)
- [ ] 2.3 Why a house has none of the luxury, worked out when it is read (design D2)
- [ ] 2.4 What the player's merchants drink in a season, read-only (design D3)
- [ ] 2.5 The determinism fixture ends in the same world as before, after its short and its 36,000-tick run
- [ ] 2.6 Refactor; `SCENARIO_COVERAGE_STRICT=1 make test-scenarios` for the scenarios of this milestone

## 3. M3 — The player reads it (UI PR, on a Mac)

- [ ] 3.1 Tests-first: the scenarios of `platform-shells`, and the words of all four cultures in English and German; confirm red
- [ ] 3.2 The banner as a fourth sailing note, with the way to the market when no island grows the crop (design D1)
- [ ] 3.3 The reason on the house card, in place of the "Next" line and the tax line (design D2)
- [ ] 3.4 The market's line and the count in Research (design D3)
- [ ] 3.5 German with the glossary's "Kaufleute" and "Bürger"; `l10n-check` passes
- [ ] 3.6 `SailingNote`, `Inspector`, `MarketSheet` and `ResearchPanel` in `design/web`
- [ ] 3.7 Refactor; `SCENARIO_COVERAGE_STRICT=1 make test-scenarios` with no uncovered scenario from this change; shots of all four places on iPhone (both ways up), iPad and Mac

## 4. M4 — Do players act on it?

- [ ] 4.1 Tests-first: write down before the playtest what counts as understood: the player says why the family fell back, and starts to sail within ten minutes
- [ ] 4.2 One playtest run that stays at home until the banner; if players read it and stay stuck, propose the import of 15 (design D4, Risks)
- [ ] 4.3 `make lint && make format`, `openspec validate say-why-beer-runs-out`
