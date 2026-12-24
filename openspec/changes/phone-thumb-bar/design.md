## Context

The canvas [Citybuilder phone HUD](https://claude.ai/artifact/Lrg87gsTCrNn5MZdA8PPAy) holds the approved design. Read a board by its file name, for example `o2-p-rest.dc.html`. In the names, `p` is an iPhone of 402 by 874 points in portrait, `l` the same phone in landscape, `s` an SE of 375 by 667 points and `x` the SE in landscape.

| Board | Shows |
|---|---|
| `o2-{p,l,s,x}-rest` | the resting bar and the top row |
| `o2-{p,l,s,x}-choose` | the build tray |
| `o2-{p,l,s}-arrows` | PR 1: the placement bar with the arrows kept |
| `o2-{p,l,s}-stocks`, `o2-{p,s}-all` | the stocks panel, short and full |
| `o2-{p,l,s,x}-paused`, `o2-p-pausedplace` | the pause strip, and placing while paused |
| `o2-{p,s}-house`, `o2-{p,s}-market` | the docked callout and the market |
| `o2-p-hint` | the first hint |
| `motion-*` | the map glide and the bar swap, with and without Reduce Motion |

PR 1 is built separately and moves ✗, ✓, price, materials and the refusal reason into a placement bar. It owns the spec edits to "Placement HUD". This change does not repeat them. `o2-p-undo` and `o2-p-road` belong to #410 and #411.

Safe areas used for every size below: 402 by 874 has 62 top and 34 bottom; 874 by 402 has 62 at the sides and 21 bottom; 375 by 667 has 20 top; 667 by 375 has none.

Swift sources are under `Packages/CityUI/Sources/CityUI/` unless a path says otherwise.

## Goals / Non-Goals

**Goals:**
- A thumb reaches every frequent action on an iPhone: build, place, stocks, pause, speed.
- The first house takes 4 taps (Build, House, the map, ✓), the next one 2, another building of the same category 3.
- The town stays visible. The resting HUD covers at most 20% of an iPhone and 26% of an SE.
- Each PR leaves a complete game that can be released.

**Non-Goals:**
- Any change to iPad, Mac or Apple TV. Their views stay in place, and new code runs only when `HUDLayout.isPhone` is true.
- Removing the arrows around the ghost. They stay until a test on a real phone shows that tapping and dragging is precise enough.
- Undo (#410) and straight road drags (#411).
- New art. Pictures and icons come from the existing atlases and symbols.

## Decisions

### D1: One slot for panels, held in the session
A new `PhonePanelSlot` on `GameSession` says which panel is open: none, tray, stocks, callout or tool strip. Each "open" call closes the others and applies the clearing rules of "One panel at a time on iPhone". Views only read it. The pause strip shows when the slot is empty and the game is paused.

*Alternative:* each view closes the others itself, as First steps and the stocks tray do today. With five panels that is twenty rules in five files, and tests would need views.

### D2: The tray keeps its state while a placement is pending
The tray has three states: closed, open, and suspended with its scroll position. A map tap with an armed tool moves open to suspended and shows the placement bar. ✓ and ✗ move suspended back to open. A placement from the long-press tile menu starts from closed and returns to closed.

Placing clears neither the tool nor the tray, so a second house takes two taps. #455 cancels a pending placement whenever `selectedTool` changes. "Changing the building while placing" therefore needs its own session function, which replaces the kind of the pending placement and the armed tool in one step. It must not go through `selectTool`.

A map tap while the tray is reopened over a ghost moves the ghost and brings the placement bar back.

### D3: PR 2 works under today's dock
PR 2 replaces the drawer but keeps today's five-item dock and rail, so it can ship before PR 3. In PR 2 a second tap on the highlighted category closes the tray. PR 3 adds Done, and from then on a category button only scrolls ("Category buttons under Done").

### D4: Tile badges use the island under the camera
A tile checks materials with `costBreakdown(for:anchor:)` at the camera's center tile and `GhostCost.isShort`, and money against `BuildingCatalog.spec(for:).cost`. This is what the tool strip does today without a hover. A short tile still arms, because a site can wait for its materials.

A tile shows the tech's name beside a lock, not "Needs Mining", because 84 points do not hold the sentence in German. `drawerCaption(for:)` in `ResearchPanel.swift` builds "Needs <Tech>" from hard-coded English. PR 2 takes it from the string table instead (`placement.needsMore`, "Needs %@") and uses it for VoiceOver.

### D5: Stocks list what matters
A good is on the short list when at least one of these holds for the island under the camera:
1. Its count is above 0.
2. A player house there has it in `population.tier.needs(in: culture)`.
3. A player building there takes it as an input of `ProductionCatalog.recipe(for:)`.

"Short" marks a count of 0 with 2 or 3 true. The full list is today's `stocksRow`, so N equals its count. The function is pure, takes the world and an island, and has no view code.

### D6: Banners and hints
Timed banners wait while a placement is pending, because a banner would cover the ground the player is choosing. The deficit hint does not wait: it holds the simulation and needs an answer. The first hint reads "Tap Build and pick a house." and keeps its stored flag, so players who dismissed the old hint do not see a new one.

### D7: Menu buttons in landscape
On 667 by 375 points the top row takes 330 points, which leaves room for five buttons of 44 points. A game can have eight. A pure function takes the free width and the list of menus and returns the visible ones and the rest for More. Shrinking the buttons was the alternative; it breaks the 44-point rule.

### D8: The pause menu gets its own flag on iPhone
Today `session.isPaused` also means "the pause sheet is open". Three places depend on that, and all three need the new flag `isPauseMenuPresented` on iPhone:
- the sheet binding in `CityRootView` (`CityUI.swift`),
- `isAnySheetPresented`, which would otherwise close the tray whenever the game is paused,
- `presentsSettings(fromPauseSheet:settingsPresented:isPaused:)`, which picks the sheet that Settings opens from.

A session property, `pausesInPlace`, is true on a phone and false elsewhere, set the way `confirmsBuildingPlacement` is. Tests set it directly. `dismissPause` clears only the menu flag when `pausesInPlace` is true. Esc and the Apple TV Menu button keep setting `isPaused`.

Choosing a speed still resumes a paused game ("Game speed"). In route mode the bar is hidden, so pause and speed are out of reach until the player commits or cancels, as with today's dock.

### D9: Commands apply while the game is paused
`World.tick()` drains the command queue, and a paused session never ticks. A house confirmed while paused would stay invisible until the game resumes. PR 4a adds a `World` function, `applyQueuedCommands() -> [WorldEvent]`, that drains the queue through the same `apply` and stops there. `tick()` calls the same private drain, so both paths run the same checks.

`GameSession.enqueue` calls it when `isPaused` and `pausesInPlace` are both true, then refreshes the snapshot, HUD, route list, minimap, First steps, banners and audio through the code that `step()` uses after a tick. That code moves out of `step()` into a new file, because `CityUI.swift` has no room.

The deficit hint and chapter cards also stop the simulation, but they wait for an answer, so commands do not apply under them.

**Trades:** `tick()` books trade events into statistics and goal counters after the systems have run. The new function books its own events the same way, or a trade made while paused would be lost. The goal system then sees the sale in the next tick instead of the one after.

**Determinism:** the function reads no clock, draws no random number and leaves `tickCount` alone. Nothing runs between the end of one tick and the drain at the start of the next, so applying placements early gives a byte-identical world, and a CityCore test proves it. Equal inputs still give equal worlds, because the request is part of the input sequence.

**Framework-free core:** the function uses only `CityCore` types. No new import.

*Alternatives:* showing ghosts until the game resumes (rejected: the player cannot see what the money was spent on, and a second building could not connect to a first); ticking once per command (rejected: time would advance).

### D10: Docked callout and market
In portrait on iPhone, `DockedCalloutView` replaces the floating callout. It reuses the callout's models (title, tier, key lines, chips, problem, market rows), so no text or rule changes. Landscape keeps the callout beside the building with today's market list, because a docked panel of 60% of 375 points holds no list.

Actions opens the existing long-press tile menu for the selected tile. Demolish asks first, as today.

The market's quantity switch is per opening and starts at 1×. A button shows the price for the chosen quantity, and the rules that disable Buy 5 and Sell 5 today apply to 5×.

The map moves when the callout would cover the selected building. The canvas shows this only for the ghost. Without it, tapping a house in the lower part of the screen would hide that house.

### D11: Map glide
The glide is `travel(t) = v × 0.2 × (1 − e^(−t / 0.2))`, in points, with `v` capped at 2,000 points per second. After 0.7 seconds 97% of the way is done, and the glide ends when less than half a point is left. A new value type, `MapGlide`, holds the start time and velocity. `frameWillRender` steps it like `CameraGlide` and feeds the difference to the pan function, whose clamp ends the glide at the map's limits.

`handlePanDelta` clears a running glide today. The step must use an inner function that does not. `DragGesture.Value.velocity` in `onEnded` gives the speed.

**Stopping:** SwiftUI's drag starts after 10 points, too late for "a touch stops the map". The scene sees the touch first. `IsoWorldScene.touchBegan` asks a new sink, which returns whether this touch stopped a glide. If it did, the scene starts no stroke, so the touch cannot tap or paint, and the long-press handler ignores it.

*Alternative:* a zero-distance SwiftUI gesture over the map (rejected: a recognised drag cancels the scene's touches, and taps would stop working).

### D12: Strings
English and German, in `Localizable.xcstrings`. Existing keys: `common.done`, `common.close`, `commands.pause`, `pause.resume`, `pause.title`, `routes.paused`, `build.category.*`, `build.road`, `tool.demolish`, `hud.*`, `touch.actions`, `inspector.details`, `inspector.need.shortTag`, `market.title`.

| New text | German | PR |
|---|---|---|
| Build | Bauen | 3 |
| Stocks | Vorräte | 3 |
| Speed | Tempo | 3 |
| All goods (%lld) | Alle Waren (%lld) | 3 |
| Only what matters | Nur wichtige | 3 |
| Tap Build and pick a house. | Tippe auf „Bauen“ und wähle ein Haus. | 3 |
| You can still build. | Bauen geht trotzdem. | 4a |
| Menu | Menü | 4a |
| More goods (%lld) | Weitere Waren (%lld) | 4b |
| %lld in stock | %lld im Lager | 4b |

The owner can still change the German wording on the canvas.

### D13: PR 4 is three PRs
Pause, callout and glide share no code and together pass 500 lines. 4a, 4b and 4c each start from `main` after PR 3, in any order. Only 4a touches CityCore, and only 4c touches CityRender2D.

## Risks / Trade-offs

- [The arrows keep coverage at 25.3% on the SE in portrait while placing, just over the 25% goal; 22.2% without them] → accepted until the real-phone test.
- [In landscape the placement bar and the arrows meet at the bottom right] → the map moves so that the ghost and its arrows stay together and clear of the bar. Moving only the arrows separates them from the ghost. The first milestone checks this in PR 1.
- [PR 1 or the open PRs #455, #458 and #462 land with other wording] → every PR starts by comparing the MODIFIED blocks here with `main` and carrying later wording over. Archiving replaces whole requirements, so a stale copy would undo a fix.
- [`add-minimap` and `add-orders` also describe the phone layout and are not archived] → this change states its rules for them as new requirements and does not edit theirs.
- [Taking pause out of a sheet changes who owns `isPaused`] → D8 names every reader; PR 4a tests iPad and Mac behaviour too.
- [A swipe that ends a pan just before a tap could make the tap only stop the glide] → glides are short, and a release under 100 points per second starts none.
- [Coverage and target sizes were measured on mockups in a browser, not on a phone] → each PR repeats the measurement in the iOS Simulator. The arrow decision needs a real phone.

## Migration Plan

The PRs merge in the order 2, 3, then 4a, 4b and 4c. Each can be reverted on its own. Saves do not change. The stored first-hint flag keeps its key.
