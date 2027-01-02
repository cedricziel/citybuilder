# Release sweeps

`run-release-sweeps.sh` runs the PlayerBot balance sweeps on the dev Mac, one after another, against a snapshot of `Packages/CityCore`.

## One sweep at a time

A full run takes hours and uses every core. Two runs at once slow each other down and starve other agents. Agents ask the orchestrator for the single sweep slot first and start a full run only once they have it. Smoke runs with `SWEEP_SEEDS=1` don't need the slot.

## Run it

Snapshot the package, so you can keep editing the worktree during the run:

```sh
rsync -a --exclude .build Packages/CityCore/ <dir>/CityCore/
scripts/sweeps/run-release-sweeps.sh <dir>/CityCore <out-dir>
```

The build goes into the snapshot's own `.build`. Run the script in a terminal or as a background job, and wait for `<out-dir>/DONE`.

Each sweep runs `RIVAL_SWEEP=1 nice -n 10 xcrun swift test -c release -Xswiftc -enable-testing --package-path <snapshot> --filter ...`. It uses `xcrun swift` because the `swift` on `PATH` on the dev Mac is a swiftly toolchain that doesn't match the Xcode SDK.

| Sweep | Tests | Lines |
|---|---|---|
| `solvency` | the solvency tests, the no-market control and the order-kit variants (the same filter as the `rival-sweep` workflow) | `SOLVENCY_SWEEP`, `GUIDE_SWEEP` |
| `pacing` | `midGamePacingAcrossSeeds` with `PACING_RETENTION=1`: 180 games (seeds 0–9 × 3 difficulties × 2 layouts × 3 bot orders, market on), each to year 10 | `PACING_SWEEP` |
| `rivals` | `scenarioRivalsAreViableAcrossSeeds` | `RIVAL_SWEEP` (60 lines) |

Each `PACING_SWEEP` line has `merchantsAtTen`, `heldShare` (the share of bot turns in years 8–10 with 20 or more merchants) and `meanLate` (the mean merchant count over those turns).

## Output

For each sweep, `<out-dir>` gets `<name>.log` (the full test output) and `<name>.txt` (only the sweep lines). At the end the script writes `DONE` with one exit status per sweep, such as `solvency=0`. It deletes `DONE` at the start, so a `DONE` file means the run finished.

A failing sweep doesn't stop the next one. A non-zero status means a balance assertion failed or the build broke; the `.log` says which.

## Options

Other environment variables pass through to the tests:

- `SWEEP_SEEDS=N` keeps the first N seeds of every sweep, and of the 30-seed market controls. `SWEEP_SEEDS=1` smoke-tests the script in a few minutes.
- Pacing only: `PACING_ORDERS=1`, `PACING_FULL=1`, `PACING_DIFFICULTIES=normal`, `PACING_CAREFUL_ONLY=1`.

## Not included

The events sweeps (`guidedHardStartWithFireSeason`, `forcedFireFirstHour`; lines `GUIDE_SWEEP events` and `FIRE_SWEEP`) aren't in the script. Run them by hand with the same command and their `--filter`.

The island games (`add-reason-to-sail`, `add-regular-delivery`) aren't either. `--filter IslandGameSweepTests` runs their gates on seeds 0–4 on Normal. `ISLAND_WIDE=1 swift test ... --filter islandGamesReport` plays seeds 0–9 at every difficulty and prints one `ISLAND_SWEEP` line a game, with no gate.

The settlement sweep (`settle-a-new-island` D9) isn't in the script either. It plays an hour of an island game with islands to settle, as a small town and as a growing one. `--filter IslandSettlementSweepTests` with `RIVAL_SWEEP=1` runs its gates on seeds 0–4, Normal and Hard, at the prices in the game data. A town that settles is compared with a twin that doesn't: on Normal it can pay within the hour, it never goes bankrupt or below zero after paying, and a growing town reaches the Renaissance and its 40th merchant no later in the median and by at most a minute on any map. On seed 0 on Normal both towns land and build a port and a hut, and the growing town gets wood home. The small town’s stores are full, so its ship waits there with the load.

`SETTLE_SWEEP=1` prints one `SETTLE_SWEEP` line a game, with no gate:

```sh
SETTLE_SWEEP=1 xcrun swift test -c release -Xswiftc -enable-testing --package-path <snapshot> --filter islandSettlementReport
```

Each map is played by a town that settles (`arm=settles`, up to two islands), a small town that settles once (`arm=one`), and a twin that never does (`arm=twin`). `SETTLE_TOWNS=small,growing`, `SETTLE_DIFFICULTIES`, `SETTLE_ARMS`, `SETTLE_SEEDS=0-9` and `SETTLE_EVENTS=1` split a run into parts. The prices are game data: to try others, change `island-start` in `GameData/packs/core.yaml`, run `make gamedata`, and take the snapshot again.

## In CI

`.github/workflows/rival-sweep.yml` runs the same tests weekly, one job per sweep. It also sets `PACING_ORDERS=1` for pacing, and runs pacing as one job per difficulty (`PACING_DIFFICULTIES`). A run started by hand with the `careful_only` input plays the careful bot order alone and leaves out the order-kit arm:

```sh
gh workflow run rival-sweep.yml --ref <branch> -f careful_only=true
# One sweep instead of all of them.
gh workflow run rival-sweep.yml --ref <branch> -f sweep=islands
```

Each job uploads an artifact named `rival-sweep-<job>` with the `.log` and `.txt` files, where `<job>` is `rivals`, `solvency`, `islands`, `settlement`, `pacing-easy`, `pacing-normal` or `pacing-hard`. A job whose sweep fails or runs past 150 minutes still uploads the lines it printed.
