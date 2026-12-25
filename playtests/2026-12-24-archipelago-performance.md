# The archipelago as the default map: not yet (2026-12-24)

**Verdict: keep "Single Island" as the default for now.** An archipelago town stutters, and most of the stutter comes from one piece of repeated work that a small change can remove. After that change, a reading on the owner's iPhone decides.

> **Measured before #499.** That change keeps the ground when a tree falls, which is change A below and the largest cost found here. The figures and the verdict describe `6ea06885`, not today's game. Whether the archipelago is smooth enough is decided by readings on an iPhone, on a release that holds #499 and #545.

All figures come from an M1 Pro Mac and its iPhone 17 simulator. **They do not prove iPhone speed.** They show which work is wasteful and how the two maps compare.

## Setup

- **Build:** `6ea06885` in Release configuration, with uncommitted timing code ([timing.patch](2026-12-24-archipelago-performance/timing.patch)).
- **Maps:** the single island is 96 × 96 tiles, the archipelago 300 × 300. Both use seed 0 and Normal.
- **Fresh:** a new game. The archipelago has two rivals.
- **Town:** about 100 player buildings and 450 roads at year 5. In the archipelago, the rivals add 112 buildings. A script made these towns, so they are not played ones, and they own no ships.
- **App runs:** 8 s to settle, then 40 s of measuring. The simulator ran at a machine load of 9 to 28. The Mac app ran at 40 to 50, because other projects were busy.

## Frames

A smooth frame takes 16.7 ms. All frame times are gaps between frames, in milliseconds.

### iPhone 17 simulator

| World              | Speed | Average | Typical | Slowest 5% | Worst | Over 34 ms |
| ------------------ | ----- | ------- | ------- | ---------- | ----- | ---------- |
| Single, fresh      | 1x    | 16.7    | 16.7    | 16.9       | 19    | 0          |
| Single, fresh      | 3x    | 16.7    | 16.7    | 16.9       | 50    | 4          |
| Single, town       | 1x    | 16.8    | 16.7    | 16.7       | 50    | 1          |
| Single, town       | 3x    | 17.0    | 16.7    | 20.5       | 67    | 2          |
| Archipelago, fresh | 1x    | 17.3    | 16.7    | 17.0       | 116   | 25         |
| Archipelago, fresh | 3x    | 17.0    | 16.7    | 16.8       | 67    | 12         |
| Archipelago, town  | 1x    | 20.7    | 16.7    | 47.9       | 80    | 167        |
| Archipelago, town  | 3x    | 29.1    | 29.6    | 51.8       | 163   | 365        |

Moving the camera steadily over the archipelago town at 1x gives the same result: 165 frames over 34 ms.

### Mac app

| World             | Speed | Typical | Slowest 5% | Worst | Over 34 ms |
| ----------------- | ----- | ------- | ---------- | ----- | ---------- |
| Single, town      | 1x    | 16.7    | 18.6       | 235   | 4          |
| Single, town      | 3x    | 16.7    | 25.4       | 42    | 3          |
| Archipelago, town | 1x    | 16.7    | 40.4       | 85    | 162        |
| Archipelago, town | 3x    | 17.3    | 41.7       | 112   | 379        |

## Simulation, saves and memory

Without the app, on the Mac. Times are typical / worst.

| World              | One tick      | One snapshot  | Create the world | Save       | Save size |
| ------------------ | ------------- | ------------- | ---------------- | ---------- | --------- |
| Single, fresh      | 0.02 / 0.6 ms | 0.02 / 0.2 ms | 3 / 9 ms         | 4 / 6 ms   | 82 KiB    |
| Single, town       | 1.1 / 2.2 ms  | 0.75 / 1.5 ms |                  | 16 / 17 ms | 332 KiB   |
| Archipelago, fresh | 0.3 / 1.0 ms  | 0.2 / 0.6 ms  | 18 / 19 ms       | 30 / 31 ms | 731 KiB   |
| Archipelago, town  | 2.7 / 7.0 ms  | 1.4 / 3.2 ms  |                  | 64 / 97 ms | 1.2 MiB   |

- **Starting a game:** the scene's first update takes about 0.65 s on both maps. The time from the tap to the first frame was not measured.
- **Memory in the simulator, town:** 64 to 67 MB on the single island, 70 to 77 MB in the archipelago. The peaks were about 270 and 330 MB.

## The top three costs

From a 25-second profile of the Mac app: the archipelago town at 3x.

1. **Ground transitions, 38% of the main thread.** This causes the stutter. Every felled or planted tree rebuilds the transitions of all 90,000 tiles (`TerrainCorners.swift:88`, called from `IsoWorldScene.swift:381`). That takes about 29 ms, against 3 to 4 ms on the single island. Trees changed in 36% of the ticks. The result is the same each time, because forest counts as grass there.
2. **Ground shading, about 0.7 of a processor core in the background.** The whole map's shading is redrawn after each change to trees or buildings (`GroundMacroField.swift:68`, started from `IsoWorldScene+Ground.swift`). Frame times do not show it. On a phone it could cost heat and battery, which was not measured.
3. **Ticks, 23% of the main thread, and snapshots, 12%** (`CityUI.swift:259`, `:263` and `:420`). Choosing where carriers go (`World+Carriers.swift:122`) and which market serves which house (`World+Porters.swift:117`) take about 10% each. At 3x, three ticks and three snapshots run in a row (`CityUI.swift:280`) and take about 16 ms, which is a whole frame.

The world snapshot is rebuilt every frame, as the design suspected. At about 1.5 ms it is not the main cause.

## What needs work

| Change                                                                         | Size (estimate)  | When                  |
| ------------------------------------------------------------------------------ | ---------------- | --------------------- |
| **A.** Skip the transition rebuild when only trees changed                     | 30 to 60 lines   | Before the switch     |
| **B.** Reuse a snapshot until something changes, and take one per timer firing | About 100 lines  | Before the switch     |
| **C.** Redraw the shading only around the changed tile                         | 150 to 250 lines | After the iPhone test |
| **D.** Keep market service and carrier targets until roads or buildings change | 150 to 250 lines | After the iPhone test |

- **A was tried with a local switch** (`PERF_FIX` in the patch). Frames over 34 ms in the archipelago town:

  | Speed | Simulator, today | Simulator, with A | Mac, today | Mac, with A |
  | ----- | ---------------- | ----------------- | ---------- | ----------- |
  | 1x    | 167              | 10                | 162        | 2           |
  | 3x    | 365              | 10                | 379        | 102         |

  The simulator run at 1x still had three frames over 100 ms, the worst 188 ms. Status icons explain part of that (92 ms in one frame). The rest is unexplained.

- **3x needs B as well.** With A alone, the average frame at 3x is 19.9 ms, and the spec asks for 16.7 ms or less. The risk in B is that camera moves and commands must still show at once.
- **D touches the simulation**, so it carries a risk to determinism. The design allows 5 ms per tick on the slowest iPhone, and this Mac already peaks at 7 ms.
- **No blocker found:** creating the world, saving, memory, and the ticks of a fresh game. Autosaves are written in the background; only leaving the app waits for one.
- **On both maps:** the first status icon costs about 25 to 60 ms, once.

## Not measured

- a real iPhone
- a followed ship, and 20 minutes of play, which the design's gate requires
- heat and battery
- three rivals

## A check on the owner's iPhone, under 5 minutes

This works with the TestFlight build of 0.2.15, by eye. German labels are in brackets.

1. Turn off Low Power Mode. Start a new game: Sandbox (Freies Spiel), Single Island (Eine Insel), Normal.
2. Drag the map slowly in circles for 45 seconds at 1x. This is the comparison.
3. Go back to the title and start the same game with Archipelago (Inselgruppe).
4. Drag for 60 seconds at 1x, then 60 seconds at 3x. Look for short jerks that repeat every second or two.
5. If there is an older archipelago save with a big town, repeat step 4 there. It says far more than a fresh game.
6. Note the iPhone model, "smooth", "small jerks" or "clear jerks" for each part, and whether the phone got warm.

Jerks in a fresh game already fail the gate. A smooth fresh game does not pass it, because the gate asks for year 5.

A release build shows no reading of its own. `PerfOverlay.swift` exists, but nothing uses it. The smallest addition is a "Show performance" switch in Settings, off by default, that shows the average and worst frame of the last 10 seconds, the frames over 34 ms and the last tick's time.

## Repeat the measurement

Work in a throwaway worktree, and never commit the patch.

1. **Apply the timing code:** `git apply playtests/2026-12-24-archipelago-performance/timing.patch`. It fits `6ea06885`; a later commit may need small changes by hand.
2. **Make the four worlds and the figures without the app.** The run takes about two minutes, after the build.

   ```bash
   mkdir -p bench/Sources/bench
   cp playtests/2026-12-24-archipelago-performance/bench-package.swift.txt bench/Package.swift
   cp playtests/2026-12-24-archipelago-performance/bench.swift.txt bench/Sources/bench/main.swift
   cd bench && swift run -c release bench "$PWD/worlds"
   ```

   Each world is saved under `bench/worlds/<name>/`, where the name is `single-fresh`, `single-town`, `arch-fresh` or `arch-town`.

3. **Build the app in Release** and install it on a simulator of your own. For the Mac, use a copy with its own bundle ID and an app sandbox, so it never reads real saves.
4. **Launch it** with `-uiTestStartGame` and these arguments. The app writes its figures to the log after 8 seconds and then every 40.

   | Argument            | Meaning                                              |
   | ------------------- | ---------------------------------------------------- |
   | `PERF_WORLD=<path>` | The save to open                                     |
   | `PERF_LOG=<path>`   | Where the figures go; without it nothing is measured |
   | `PERF_SPEED=3`      | 1, 2 or 3                                            |
   | `PERF_PAN=1`        | Moves the camera in circles                          |
   | `PERF_FIX=1`        | Turns on the trial of change A                       |

   A sandboxed Mac copy can only read and write inside its own container. If the log says `WORLD NOT LOADED`, the run measured the wrong world.

5. **Use the second block of the log,** the 40-second window. The first 8 seconds include loading.
6. **Watch the load** with `uptime`, and note it with the figures. Booting a simulator pushes it into the hundreds for some minutes.
