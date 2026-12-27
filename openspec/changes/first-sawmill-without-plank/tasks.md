## 1. CityCore

- [x] 1.1 Failing tests for every scenario of `buildings-and-construction`
- [x] 1.2 `Building.waivedMaterials` and `materialCost`, set at placement
- [x] 1.3 Waiting sites, carriers, statistics and undo read the building's cost

## 2. CityUI

- [x] 2.1 Failing tests for every scenario of `platform-shells`
- [x] 2.2 Build tray, placement bar, ghost cost, site card and stocks page show the real cost

## 3. Checks

- [x] 3.1 `openspec validate`, full tests, coverage, lint
- [x] 3.2 `SWEEP_SEEDS=1` smoke run, before and after
- [x] 3.3 Full release sweeps, before and after: main b55e1692 against this change, all four pass on both sides

| Sweep | Number | Before | After |
|---|---|---|---|
| Solvency | guided Hard residents, mean (one island / archipelago) | 90 / 92 | 98 / 94 |
| Solvency | market Normal residents, mean | 128 / 155 | 146 / 160 |
| Islands | settled merchants, buys/byHand | 24.6 | 28.0 |
| Islands | settled merchants, sails/byHand | 37.2 | 34.6 |
| Islands | settled merchants, buys/delivery (#864) | 35.8 | 15.9 |
| Rivals | all | | identical |
| Pacing, 180 games | merchants at year 10, mean / median | 27.9 / 24 | 26.6 / 24 |
| Pacing, easy one island | merchants at year 10, mean (games at 0) | 16.0 (0) | 14.0 (5) |
| Pacing, normal one island | merchants in years 8-10, mean | 21.5 | 16.6 |
| Pacing, hard archipelago | merchants at year 10, mean | 48.5 | 37.9 |
