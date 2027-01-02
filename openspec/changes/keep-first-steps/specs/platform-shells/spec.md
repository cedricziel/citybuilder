## ADDED Requirements

### Requirement: First steps show until they are met

The game screen SHALL show a "First steps" guide while at least one step is open, the game is not over, the player has not hidden the guide, and the session has not seen every step met. It SHALL show in every game mode and difficulty, with no time limit. It SHALL NOT pause the simulation or take input focus.

#### Scenario: Guide shows on a new game

- **WHEN** a session starts on a new game at tick 0
- **THEN** the guide shows with all five steps open and the simulation is not paused

#### Scenario: Guide stays past year one

- **WHEN** the in-game date reaches the second year with a step still open
- **THEN** the guide still shows

#### Scenario: Guide leaves when every step is met

- **WHEN** the last open step is met
- **THEN** the guide does not show again in that session

### Requirement: The five first steps

The guide SHALL list five steps, each met by what the player owns or does:

1. "Build a farm": an operational farm with a road beside it.
2. "Make planks: a lumberjack and a sawmill": one of each, operational.
3. "Build 3 houses on a road": 3 operational houses with a road beside them.
4. "Earn more tax than upkeep": one collection's tax, as `World.playerTaxAndUpkeep` reports it, above its upkeep.
5. "Sell surplus at the market": one unit sold at a town center market this season.

#### Scenario: Farm step met by a farm

- **WHEN** a farm the player placed beside a road finishes construction
- **THEN** the "Build a farm" step is met

#### Scenario: A farm without a road doesn't count

- **WHEN** a farm the player placed away from any road finishes construction
- **THEN** the "Build a farm" step is still open, and a road laid beside the farm meets it

#### Scenario: Planks step needs both buildings

- **WHEN** the player owns an operational lumberjack hut and no sawmill
- **THEN** the "Make planks" step is still open

#### Scenario: Guide tracks the houses step

- **WHEN** the player owns 2 operational houses on a road and a third house on a road finishes construction
- **THEN** the "Build 3 houses on a road" step is met

#### Scenario: Houses off the road don't count

- **WHEN** the player places 3 houses with no road beside them and they finish construction
- **THEN** the "Build 3 houses on a road" step is still open

#### Scenario: Tax step needs more tax than upkeep

- **WHEN** one collection's tax equals its upkeep
- **THEN** the "Earn more tax than upkeep" step is still open

#### Scenario: Market step met by a sale

- **WHEN** the player sells 5 planks at the town center market
- **THEN** the "Sell surplus at the market" step is met

### Requirement: A first step stays met

A step SHALL count as met when the world meets it as it stands, so a loaded save shows the steps its world meets, and SHALL then stay met for the rest of the session. Buildings of other owners SHALL NOT count. A season in the town's statistics with tax above upkeep SHALL meet "Earn more tax than upkeep", and one with goods sold SHALL meet "Sell surplus at the market".

A session that starts on a town past the first hour SHALL show no "First steps" guide and no banner for it, whatever the town has lost since. A town is past the first hour when it has merchants, or had them in a season in its statistics, or when citizens live in 10 or more of its houses, or when it has run for 40 seasons and is past the medieval age or has research that a new game in its age does not start with. Citizens in fewer houses SHALL NOT count by themselves, since a first house becomes citizens by itself. This is judged when the session starts: a town that gets there during a session SHALL keep its guide until it is loaded again. The save SHALL NOT record anything new for this.

#### Scenario: Rival buildings don't count

- **WHEN** a rival owns an operational farm, lumberjack hut, sawmill and 3 houses on a road, and the player owns none
- **THEN** every step of the player's guide is open

#### Scenario: Market step stays met after the season

- **WHEN** the player sold at the market and a new season resets the market ledger
- **THEN** the "Sell surplus at the market" step is still met

#### Scenario: Loaded save shows its steps

- **WHEN** a session starts on a save whose player owns an operational farm, lumberjack hut and sawmill
- **THEN** the guide shows the farm and planks steps as met

#### Scenario: A kept season's sale meets the market step

- **WHEN** a session starts on a town with the other four steps met and a sale in an earlier season
- **THEN** no "First steps" guide shows, the next goal card shows and no banner does

#### Scenario: A kept season's tax meets the tax step

- **WHEN** a session starts on a town with a season of $6 tax and $5 upkeep in its statistics
- **THEN** the "Earn more tax than upkeep" step is met

#### Scenario: A town with merchants knows the basics

- **WHEN** a session starts on a town that has merchants, or had them in an earlier season, and has no farm
- **THEN** the next goal card shows in place of "First steps"

#### Scenario: Citizens in ten houses know the basics

- **WHEN** a session starts on a town with citizens in 10 houses
- **THEN** the next goal card shows in place of "First steps"
- **AND** with citizens in 9 houses the guide shows

#### Scenario: Reaching ten houses keeps the card until the next load

- **WHEN** citizens move into a tenth house during a session
- **THEN** the guide stays, and the town shows none when it is loaded again

#### Scenario: A halfway town with citizens keeps its open steps

- **WHEN** a session starts on a young town with a farm, one house of citizens and a sale in an earlier season
- **THEN** the guide shows the farm, tax and market steps met and the other steps open

#### Scenario: An old town is not sent back

- **WHEN** a session starts on a town that has run for 40 seasons, has no merchants, and has research past how its game started
- **THEN** the next goal card shows in place of "First steps"

#### Scenario: A town halfway through keeps its open steps

- **WHEN** a session starts on a young town of peasants with one farm
- **THEN** the guide shows the farm step met and the other steps open

### Requirement: First steps say why

Each step SHALL carry one line saying why it matters: farms feed residents, a house needs planks, residents pay tax, tax against upkeep decides the treasury, and the market turns surplus into cash. A line that names a gesture SHALL use the platform's verb: "Tap" on iPhone and iPad, "Click" on the Mac, "Select" on Apple TV. The guide SHALL show the tax, the upkeep and the net of one collection as they stand, and SHALL mark a net below zero as negative.

#### Scenario: Guide shows the ledger

- **WHEN** one collection's tax is $12 and its upkeep is $36
- **THEN** the guide shows tax $12, upkeep $36 and a negative net of $24

### Requirement: The guide folds into its capsule

The guide's card SHALL have a button at least 44 points wide and tall that folds it into one line with the count of met steps and the net. On iPhone and iPad the line's target SHALL be at least 44 points tall. Activating the line SHALL open the card. Neither SHALL hide the guide. On a screen narrower than 600 points or shorter than 500 points the guide SHALL start folded. Assistive technologies SHALL hear the line as the count and the net in words, and SHALL be able to open and fold it. The sailing steps' card SHALL fold the same way.

#### Scenario: The corner button folds the card
- **WHEN** the player taps the button in the corner of the open First steps card on an iPhone
- **THEN** the capsule "First steps 1/5" shows, and a tap on it opens the card with the same steps

#### Scenario: The card folds on a wide screen
- **WHEN** the player activates the corner button on an iPad, a Mac or an Apple TV
- **THEN** the guide shows as its one-line form

#### Scenario: Guide collapses on short screens

- **WHEN** the game screen is 844 by 390 points
- **THEN** the guide shows as its one-line form

### Requirement: The capsule is seen to take the guide
When the player folds the guide, the card SHALL shrink and fade toward the place of its capsule over 0.3 seconds while the capsule fades in there, so the player sees where it went. Opening SHALL run the same way back. With Reduce Motion on, card and capsule SHALL only cross-fade, over 0.15 seconds. Taps SHALL work during the motion, and the numbers in card and capsule MUST NOT animate.

#### Scenario: The first fold shows where the guide went
- **WHEN** the player folds the guide for the first time with Reduce Motion off
- **THEN** the card shrinks toward the capsule's place over 0.3 seconds and the capsule is there when it ends

#### Scenario: Folding under Reduce Motion
- **WHEN** the player folds the guide with Reduce Motion on
- **THEN** card and capsule cross-fade over 0.15 seconds and nothing moves

### Requirement: The open guide stays on screen

The open guide SHALL stay on screen, scrolling where it is taller than the room under the top bar. Where the minimap sits in the bottom corner, the minimap SHALL step aside until the guide folds.

#### Scenario: Open guide scrolls on a short screen

- **WHEN** the player expands the guide on a screen too short to hold it
- **THEN** the guide ends at the bottom of the screen and every step can be scrolled into view

#### Scenario: Minimap steps aside for the open guide

- **WHEN** the minimap shows on an iPhone in landscape and the player expands the guide
- **THEN** the minimap is hidden until the guide collapses, and the tool strip does not move

### Requirement: The menu hides and shows the guide

While a guide has open steps, the menu that shows and hides the minimap SHALL have "Hide First Steps", or "Show First Steps" when it is hidden. On a device without that entry the guide's own SHALL stand among the other menus. Hiding SHALL remove card and capsule. Showing SHALL open the card with the steps met so far. The choice SHALL be kept on the device across towns and launches, and SHALL NOT be part of a save.

#### Scenario: Hiding the guide

- **WHEN** the player chooses "Hide First Steps"
- **THEN** neither card nor capsule shows, also after the app starts again

#### Scenario: The menu brings the guide back
- **WHEN** the guide is hidden with 2 of 5 steps met and the player chooses "Show First Steps"
- **THEN** the card opens with the same 2 steps met

#### Scenario: Nothing to show once all steps are met
- **WHEN** every step has been met in this session
- **THEN** the menu has no entry for First steps

### Requirement: A banner ends the first steps

When the last open step is met while the guide is not hidden, the session SHALL show a banner titled "First steps done" that points to the orders in the menu. A save that meets every step when it loads SHALL show no such banner.

#### Scenario: The last step is met
- **WHEN** four steps are met and the player meets the fifth
- **THEN** the guide leaves and the banner "First steps done" shows once

#### Scenario: A loaded town knows the basics
- **WHEN** a session starts on a save that meets all five steps
- **THEN** neither the guide nor the banner shows

## MODIFIED Requirements

### Requirement: Top bar on iPad and Mac

On an iPad and on a Mac the menu buttons MUST keep their natural width, with their labels on one line. The status pill SHALL stay centred while there is room, then move toward the leading edge. On an iPad the menus SHALL then fold into More so that the pill stays whole, and only then SHALL the pill shrink. On a Mac the pill SHALL shrink first, down to room for most island names whole, and the menus SHALL fold into More only where that pill does not fit beside them; the name is left out only where it does not fit beside More. On both, the row shows as many as fit, in their usual order (the ferry after orders and goals), More lists the rest, and while a folded orders entry has an offer waiting, More carries the offer mark and says to VoiceOver that an offer waits. A folded entry's keyboard shortcut SHALL keep working. On an iPad the date gives up its words for its symbol, then the island name shortens, then the population's caption gives way to a symbol; on a Mac the pill closes up, the date keeps its words, the population's caption gives way, then the island name shortens. Money and the population figure are never shortened, and the date's words are shown whole or not at all. A name with no room to be read SHALL be left out whole, keeping the control that opens the stocks tray. Where even the smallest pill does not fit beside the menus (on an iPad, beside More), the menus SHALL take a second row. Nothing in the bar may leave the screen.

#### Scenario: More keeps its face when the bar is short of room
- **WHEN** More is offered less room than it needs, as in an iPad window 514 points wide
- **THEN** it keeps its size and its round background

#### Scenario: The orders entry stays on one line
- **WHEN** an iPad 744, 834 or 1210 points wide shows the orders entry, in German or English, with $999,800 and a long island name
- **THEN** the top bar is one row high and no wider than the screen

#### Scenario: The Mac orders entry stays on one line
- **WHEN** a Mac window 900, 1200 or 1440 points wide shows the orders entry, in German or English, with $999,800 and a long island name
- **THEN** the top bar is one row high and no wider than the window

#### Scenario: A narrow Mac window keeps the whole date
- **WHEN** a Mac window 900, 1200 or 1440 points wide shows $1,000,287 and the orders entry, in German or English
- **THEN** the date's words show whole, and the island name shortens if anything must

#### Scenario: A narrow Mac window folds menus into More
- **WHEN** a Mac window 900 points wide shows the ferry, the orders entry and goals, in German or English
- **THEN** the top bar is one row high, the island name shows, orders and the ferry keep their buttons, and More lists what does not fit

#### Scenario: A narrow Mac window shows a long name whole
- **WHEN** a Mac window 900 or 1000 points wide shows the orders entry on "Schafgarbenmoor", with $1,000 or $999,800, in German or English
- **THEN** the whole name shows, orders, goals and the ferry keep their buttons, and More lists what does not fit

#### Scenario: A wider Mac window folds nothing
- **WHEN** a Mac window 1200 or 1440 points wide shows every menu button it can have
- **THEN** every menu has its own button and the pill gives way instead

#### Scenario: A folded minimap entry keeps its key
- **WHEN** the minimap's entry is in More and the player presses M
- **THEN** the minimap shows or hides

#### Scenario: An iPad in portrait keeps season and year
- **WHEN** an iPad 744 or 834 points wide shows the date, money, population and the island name, in German or English
- **THEN** the pill shows all of them whole in one row, and More lists the menus that do not fit

#### Scenario: Only as many menus fold as the width demands
- **WHEN** an iPad in landscape has room for every menu beside the whole pill
- **THEN** every menu has its own button and there is no More

#### Scenario: A full pill keeps the population figure
- **WHEN** an iPad mini in portrait has no room for the population's caption
- **THEN** a symbol stands in for it and the figure shows whole at full size

## REMOVED Requirements

### Requirement: First-hour guide

**Reason**: One requirement held seven behaviours, and hiding, folding and leaving change here.
**Migration**: "First steps show until they are met", "The five first steps", "A first step stays met", "First steps say why", "The guide folds into its capsule", "The open guide stays on screen" and "The menu hides and shows the guide" replace it. All its scenarios keep their titles; only "Hiding the guide" says something new.
