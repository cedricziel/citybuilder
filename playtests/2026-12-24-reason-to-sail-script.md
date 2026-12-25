# Playtest script: a reason to sail (2026-12-24)

This script checks one goal: **within an hour, a new player has a working sea route and can say why they built it.** It passes when four of five fresh testers do.

It is for playtester agents in the simulator and for the owner on a real iPhone. It needs the build of `add-reason-to-sail` section 9 or later. Before that, use it on today's game to get the "before".

## Before you start

| | Playtester agent | Owner, or a guest, on an iPhone |
|---|---|---|
| Device | The persona's own (`playtest` skill). Newcomer: iPhone 17, portrait. | Your iPhone, portrait |
| Start | Someone else starts the game: title screen, New Game, no launch flag. The tester takes over at the pause menu. | The same, in a TestFlight build. The owner may start it alone. |
| Settings | Pick "Islands"; the dialog opens on "One island". Change nothing else. The tester must not see this choice, because it names the ship and the second island. | The same |
| Speed | 1×, unless you find the speed button yourself. Then use what you like. | The same |
| Time | 60 minutes on the clock, or your quit rule | 60 minutes; a break is fine, write it down |

**Who counts as fresh.** Someone who has not seen this feature, this script's questions or the canvas. An agent counts as fresh in a new session that has read only its persona, the `playtest` skill, and the part "What to tell the tester". It does not read `verify`, which describes this feature. An owner's run is useful, and does not count towards the five.

**What to tell the tester**, and nothing more:

> Play a new game for an hour, the way you like. Say aloud, or write down, what you want next and why.

Do not mention ships, islands, beer or routes.

## While they play

Note the time on the clock and the date in the game when each of these happens for the first time. Leave a line empty when it does not happen.

| # | Moment | Clock | Game date |
|---|---|---|---|
| 1 | They notice the ship or the sea, and say so | | |
| 2 | They look at another island | | |
| 3 | First house of citizens | | |
| 4 | The ship's banner shows. What do they do? | | |
| 5 | A house asks for beer (or tea, wine, coffee). What do they tap? | | |
| 6 | First port on the other island | | |
| 7 | First garden there | | |
| 8 | First port at home | | |
| 9 | They tap "Bring … home". Which good? | | |
| 10 | The first load is unloaded at home | | |
| 11 | First merchants | | |
| 12 | They stop playing, and why | | |

Also write down:
- every time they are stuck for more than two minutes, with the exact text on the screen
- every tap that did nothing or did the wrong thing
- how many taps moment 9 took, counted from the tap on the port
- whether they opened "Plan a route yourself", and what for
- every time the game closed by itself: the time, and what they did last
- whether they stopped a route, and how long it took them to find Stop

Do not help. If a tester is stuck for 15 minutes, stop, and count the run as not passed.

**A route counts as working** when a ship has unloaded a good at home that was loaded on another island, and the route still runs.

## Questions at the end

Ask in this order, in these words, and write down the answers word for word.

1. What did you do in this game?
2. Did you use a ship? What for?
3. Why did you want that? *(This is the one that counts.)*
4. What would have happened without it?
5. Was there a moment when the game pushed you to do something you did not want?
6. What would you do next?

**Question 3 passes** when the answer names something the town needed that it did not have at home: "my people wanted beer, and hops don't grow here". "Because the game told me to" does not pass.

## A second run: the player who stays at home

One tester gets this instead, on a new game: "You do not like ships. Play for an hour without them."

- After "Not now", the question must not come back. Count every later message about ships or the other island. There should be at most the ship's own banner.
- They should still get at least one house of merchants, by buying at the market. Note when.
- Ask: "Did the game feel finished, stuck, or slower?" "Stuck" is a failure.
- Ask them to find the way back to the other island. It should take under a minute.

## A third run: an old save

Load an archipelago save and a single-island save from the last release, both of towns that were played for a while. Hop gardens still stand and grow, the market sells no beer, no new ship appears, and no house asks for beer. New building cards, "Ships & islands" in place of "Routes", rock kept for mines and a dearer Printing Press are expected. In the archipelago save, "Bring … home" works from a port on another island.

## Smoothness, on a real iPhone only

The simulator says nothing about this.

1. In Settings, Developer, turn on Graphics HUD if the phone has that menu. It shows frames per second in development and TestFlight builds. Without it, record the screen and note where it stutters.
2. Note the iPhone model, the iOS version, the charge and whether Low Power Mode is off.
3. In a new "One island" game: pan across the town for 20 seconds, then pinch out and in. Write down the usual and the lowest number.
4. Repeat in a new "Islands" game, over the town and over open sea.
5. Repeat after 40 minutes of play in the "Islands" game, at 1× and at the highest speed, and while the camera follows the ship.
6. Note whether the phone is hot, and how much charge the 40 minutes cost.

**Good enough:** the town pans at the screen's normal rate at 1×, nothing hangs for longer than a blink while following the ship, and step 5 is no worse than step 4.

## Report

Agents write `playtests/<date>-<persona>-<seed>.md` in the `playtest` skill's format, with screenshots, and add the table and the answers above. The owner's notes can be a photo of this page.

The one who runs the round adds a summary with one line per tester:

| Tester | Device | Route works, minute | Answer to question 3 | Passed |
|---|---|---|---|---|
| | | | | |

Report the count as it is. Three of five is not passed; say what stopped the other two.
