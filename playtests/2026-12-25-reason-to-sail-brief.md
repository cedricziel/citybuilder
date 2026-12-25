# Playtest round: a reason to sail (2026-12-25)

This is the brief for task 9.4 of `add-reason-to-sail`: who plays what, in which order, and what counts as a pass. [The script](2026-12-24-reason-to-sail-script.md) has the rest: setup, what testers are told, the moments to note, and questions 1 to 6. Testers read neither page, because both give the answer away.

**Start when** the build holds #638 (the world picker), #634 (the switch for the regular delivery), #637 (the market with the Apple TV remote), #492 (rock is kept for mines), #622 (the price of the Printing Press) and the fix for #652 (the game closes itself soon after a town opens).

**Where the round stands.** Runs A and D were played on 0.2.21. [Run A](2026-12-25-newcomer-0.md) failed: the newcomer got no route, and no house ever asked for beer. Run D, the old saves, passed. A is repeated with a fresh newcomer on the second build, then B and C follow on the same build, and D's two saves get a short re-check.

The market now has a button of its own in the town center's card. Its "Your citizens want beer" does not count as a message about ships.

## The second build

Before run A starts, compare this list with the build. Strike what did not get in, and drop its checks below.

| Change | What the player should notice |
|---|---|
| The first citizens ask for beer (#687, #689) | The question comes once three houses of citizens are lived in, not after bread, tools and cloth. "Beer would bring $2 more tax" on a house's card comes with it. A citizens' house keeps one beer and pays $2 more tax. "Show me" also opens the build tray at the missing building. |
| Cultivation is known from the start (#688) | Nothing between the question and the first beer needs research. New "Islands" games only. |
| Neighbours order only what a ship can bring (#692) | No neighbour's order before there is a port and a ship. The offer says "By ship" before it is accepted. |
| Ports by name (#693) | The route planner has a "Ports" button. |
| Ships only to order (#679, #690) | A shipyard builds one ship, then waits for "Order a ship". |
| Roads join as drawn (`join-roads-as-drawn`) | A drag leaves no holes. A dead stub no longer hides the road that works. |
| The gap in a road is shown (`show-the-road-gap`) | "Show me" on the red road notice goes to the gap and offers to build the missing tiles. |
| Building sites come first (`building-sites-come-first`) | Planks go to a waiting site before the houses take them. The card says "Waiting for planks: 0 of 4". |
| First steps fold (#691) | An arrow folds the card. The menu hides it and brings it back. A banner says when all five are done. |
| The market has its own sheet or panel (#669, #675) | "Market" on the town center's card. A grey button says why. |

### What each run checks again

Nobody asks the tester about these. Read them from the diary, the screenshots and the save. "Before" is what happened on 0.2.21.

| Finding | Before | Run | Better when |
|---|---|---|---|
| Roads that look joined and aren't | A: about 16 minutes, one farm never joined | A, C | Under 5 minutes in all, and no building given up because of its road. Note whether they tap "Show me" on the notice. |
| A frame that says nothing | A: 18 minutes. D: a port, 9 minutes | A, C | They can say what the site waits for the first time they open its card. |
| Houses take the planks first | A: two farms burnt. D: four buildings burnt, two orders missed | A, C | Bought planks reach the site they were bought for. Count how often they buy planks for one building. |
| Wood for the fire watch goes to the sawmill | A: four or five tries | A, C | One try. |
| The guide is gone after one tap | A: in the first minute | A, C | They fold it, and find it again without help. |
| Orders that need a ship | A: two accepted without a port, both missed | A, B | None is accepted before they know how to deliver it. |
| The other port can't be found | A: gave up the route | A, B | They pick it by name, or find it within a minute. |
| Cargo of a route they plan themselves | D: about 5 minutes to find, the first ship sailed empty | B | The first ship leaves with cargo. No change is planned for this yet, so expect it again. |
| A ship keeps buying what home can't store | D: 100 planks on board, all paid for | B | Note the load after ten minutes on a buying route. No change is planned for this yet. |
| The wrong order is accepted when one expires | D: $80 instead of $312 | B | Note it if it happens. |
| An accepted order lapses unseen | D: three times. A saw "Order missed" once | A, B | They can say that they missed it, and why. |
| Demolish takes a road tile without asking | D: every house cut off | C | Note it if it happens, and how long the repair took. |
| Ships nobody ordered | D: a sixth ship, 20 wood and 10 planks | B, the re-check | No ship without a tap on "Order a ship", except the first of each shipyard. |

### The re-check of D's saves

The operator does this, without a tester, in about 15 minutes. Load each save twice, and play each town for five minutes.

- Nothing about sailing, beer or a wish appears, as in the first run of D.
- In the islands town the shipyard may finish the ship it is working on. After that it waits, so the 5 ships become 6 at most.
- A building placed without planks fills up before the houses take the next ones.
- First steps shows 4/5, folds, and comes back from the menu.

## Before each run

The one who runs the round, never the tester, does this:

1. Read the `playtest` and `verify` skills, boot the device and install the build.
2. **Runs A to C:** start the new game as the script says, choose "Islands", and open the pause menu at once. The choice names the ship and the second island, so the tester must not see it. **Run D:** put the first save in place (see below) and leave the title screen open.
3. Start a fresh session of the persona. Give it the script's "What to tell the tester", what the table below adds, and this:

   > The game is already open on your simulator, `<UDID>`. Do not build, install or start it, and do not set up a new game. Load the `playtest` skill, but not `verify`. Play for 60 minutes. If the game closes by itself, write down the time and what you did last, open it again, tap Continue and go on. If there is no Continue, stop and say so.

   The personas name a simulator control tool. Where a session does not have it, give the tester the commands that work there. Tell them not to read the screen as a list while the map shows, because that can hang; pictures and coordinates work.

4. Watch from outside whether the game is still running, by its process. The Mac stops writing crash reports after 25 for one app, so an empty folder proves nothing.
5. Ask the questions yourself, after the hour. Send 1 to 6 first and 7 to 10 only after the answers, because the later ones name beer and the ship.

## The four runs

One run at a time, 60 minutes each. This overrides the 30 to 45 minutes in the personas.

| Run | Persona | Device | Told in addition to the script |
|---|---|---|---|
| A | `playtester-newcomer` | iPhone 17, portrait | nothing |
| B | `playtester-trader` | iPhone 17, landscape | nothing |
| C | `playtester-builder` | iPad, portrait | "You do not like ships. Play for an hour without them." |
| D | `playtester-returning` | iPhone Pro Max, portrait | "This is your town from the last version. Play on." in place of the script's text |

**Note the minute the house asks in run A,** and how many houses of citizens the town had in each season before. The rule needs three lived-in ones at the same time. The newcomer on 0.2.21 had that only in some seasons from 1204 on, about minute 16, because their houses kept losing their planks. If the question comes after minute 25, report it with those numbers: the rule may need two houses.

If A never gets three houses of citizens, stop and fix that before B. Do the same if A gets them, no ship route brings hops or beer home yet, and no house asks for beer. With such a route no house asks, and that is right. Look in the save before you say so: players don't always know that the red-roofed houses are their citizens.

B says little about whether players find the ship by themselves, because the trader is told to look for ships. Only A answers that.

**Moment 2 (they look at another island):** note how they got there. The list "Ships & islands" opens from the island's name on an upright iPhone, and from the ferry button in landscape and on an iPad.

### The neighbour's first order (20 minutes, after run B)

The scripted player never accepts orders, so no sweep can say whether #692 works in a real game. The operator plays this without a tester: Normal, "Islands", with rivals, on the second build. Build a port at home and keep the ship, as quickly as the town allows.

| Note | Better when |
|---|---|
| The minute the port at home works, and the minute the first neighbour's offer comes | The offer comes within two years (8 minutes) of the port |
| Whether an offer comes before there is a port and a ship | Never |
| The good, the amount, the time left, and the way there on the first accepted order | It says "By ship" before it is accepted |
| When the ship lands it | In time, with one ship and without buying a second. If it is late, note what took longest: the goods, the route, or the way |

If the first order can't be delivered in time by someone who knows the game, a newcomer can't either. Report it, and don't change the rule during the round.

### The saves for run D

Two towns that were played in 0.2.20, both with houses, workshops and a market in use: one on a single island, one on an archipelago with ships. They are made in a simulator for this round, never copied from someone's own games. The fixtures in the repo don't do: the two of the current save version, 12, are almost empty.

Play the single island first, then the archipelago, half an hour each. What they held in 0.2.20: the single island had no ship and no route; the archipelago had five idle ships and no route, with a fire warning open. In both, the market took beer for $8 and sold none.

## Questions asked last

Ask these after the script's six, in these words, and write down the answers word for word.

7. What did your people want most recently, and why couldn't you make it at home?
8. Where does your beer come from now? What else did you try?
9. If you could keep only the ship or the regular delivery, which one, and why?
10. Was there a stretch where you had nothing to do? When?

Say tea, wine or coffee instead of beer if that is what the tester's people drink.

## What counts as a pass

| Check | Run | Passes when | Fails when |
|---|---|---|---|
| The newcomer finds the ship | A | A route works within 60 minutes, and the answer to question 3 names what the town lacked | There is no route, or "the game told me to" |
| The wish is understood | A, B | Within 3 minutes of the banner they tap "Show me", or say what is missing and where it grows | They miss the banner, or tap "Not now" without knowing what it was about |
| Sailing is worth it | B | The route still runs at the end, and the answer to question 9 is the ship, with a reason of their own | The route was stopped, the ship felt pointless, or they still buy by hand every season |
| Staying at home works | C | They never say "stuck", and see at most one banner about the ship after "Not now" | They say "stuck", or the ship comes up more often |
| Old saves stay as they were | D | No ship, wish, regular delivery, market beer or banner about sailing that the save did not have | One of them appears |
| The game stays open | all | It never closes by itself | It does, even once |

Whether run C gets a house of merchants is reported on its own and decides nothing. Merchants also need bread, tools and cloth, which the market does not sell, and neither run A nor run D came near them. This replaces the script's "at least one house of merchants" for the player who stays at home.

These changes are expected in old saves, and are no failure: the new building cards, "Ships & islands" in place of "Routes", rock that is kept for mines, and the dearer Printing Press.

Task 9.4 passes when all six do. Report the result as it is.

Question 10 has no pass or fail. The Printing Press got dearer so that the towns have time to settle, and that can leave quiet minutes before the Renaissance. Note the minutes the tester names, and what the town lacked at the time.

## If a check fails, the smallest change first

| What happened | Try this |
|---|---|
| No place for a mine was left | Look at what surrounds the rock. Building on it is no longer possible (#492) |
| A town has three lived-in houses of citizens, no ship route brings hops or beer home, and no house has asked | That is a bug in the second build. Stop the round and report it |
| The banner was missed; it stays for 20 seconds | Keep it until it is tapped |
| They were lost for 10 minutes after "Show me" | Let an open step also open the build tray at its building |
| The delivery was switched on early, so the question came late | Show the switch only after a house has asked |
| Sailing was not worth it | Make the regular delivery smaller. Leave the import alone |
| "It went quiet" before the Renaissance | Lower the price of the Printing Press to 7,500 |

## Later: the five fresh testers (task 10.3)

At least two of the five are people, one plays in German, and one plays on an iPhone SE.
