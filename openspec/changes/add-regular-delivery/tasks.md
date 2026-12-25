# Tasks

The rules and option A of the canvas are approved. Building starts after #626 is merged.

## 1. PR 1: The delivery in the core (about 150 lines)

- [x] 1.1 Tests-first: every scenario of `town-market` but the scripted player's as a failing test.
- [x] 1.2 Implement to green: the amount on each age in `packs/ages.yaml`, the field in `IslandGame`, the command, and the purchase after the limits reset. It uses the purchase by hand and adds no second way to buy.
- [x] 1.3 Verify: a save from before loads with the delivery off, and games without islands are equal to `main` in the pacing sweep.

## 2. PR 2: The switch (about 150 lines)

- [x] 2.1 Tests-first, against the approved option.
- [x] 2.2 The control in the market section, on iPhone, iPad, Mac and Apple TV, in English and German, as in design D6.
- [ ] 2.3 `design/web`: the `MarketPanel` component and its preview.

## 3. PR 3: The gate (tests only)

- [x] 3.1 The scripted player can use the delivery alone, and a ship alone.
- [x] 3.2 "A ship brings more than the delivery" in the weekly island sweep. Measure the normal games of design D1 again and put the table in the PR.
