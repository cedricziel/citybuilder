# Design

## Context

`World` is the whole state, saved as a snapshot. Player input is a `Command` applied at the next tick. Materials leave the stores at the moment of placement, and a house is built in 2 seconds, so "nothing delivered or built yet" is no usable limit. Towns travel between devices through iCloud.

## Goals / Non-Goals

**Goals**
- Take back the last placement step with no loss to the player and no gain.
- The same commands give the same world.
- A town saved by this build opens in 0.2.15.

**Non-Goals**
- More than one step, redo, or undoing a demolish.
- Any control on screen. Those are later pull requests.

## Decisions

### D1. The shell marks a step

It queues `beginUndoStep` before a tap or at the start of a drag. The player's placements after it are one step: one building, or any number of road tiles. A placement outside a step ends the offer, so rivals, test bots and old tests change nothing. Alternative: group road tiles by time or adjacency in the core; a guess where the shell knows.

### D2. When the offer ends

At the next placement or a demolish; when anything of the step burns; when a good has moved in or out of it (stock, a carrier bound to or from it, supplies in a house, a finished production cycle, a planted tree, a delivery to the site); when a route sails to it; when a goal is met, since a met goal stays met and placing, finishing and undoing would tick a building goal for free; after 300 ticks, ten seconds at 3×. The shell's own countdown is ten seconds of play. Residents do not end it.

### D3. Materials return to their stores

The placement records what each store gave. The refund puts it back even past the store's limit, which a migrated store can already be. A store that is gone takes its share with it.

### D4. Nothing of undo is saved

`UndoJournal` is left out of `World`'s coding, and `SaveFile` writes `World.settledForSave()`: queued markers removed and a queued undo done. An undo queued behind any other command of the player is dropped instead, so a save never pays back what the game in play would not. A loaded town has nothing to undo.

Alternative: save version 13. An older build would then refuse the whole town for a ten-second convenience.

### D5. The shell owns the ten seconds

The pill and ⌘Z count firings of the 10 Hz timer while the game runs, so speed does not shorten them and a pause does not use them up. The core's 300 ticks only bound what a command may still take back.

iPhone and iPad share the pill. On iPad the First steps card, the stocks and the callout are elsewhere on the screen, so the pill stays beside them: hiding it for the card would take undo from new players for their first hour.

The Mac registers the step with the window's undo manager instead of replacing Edit > Undo, so a text field keeps its own undo.

Apple TV has no pill: reaching one would take focus off the map. A tool stays armed after placing and holding select did nothing then, so that hold undoes. It takes 1 second, longer than the 0.4 s tile menu hold, so that a slow click removes nothing. The step it takes back is the one on offer when select went down. A tile menu row was the other option: it needs the tool put away first, and the menu has no presentation on tvOS (#533).

A painted road is one step, from start to stop, like a swipe.

## Risks / Trade-offs

- A saved and reloaded game ignores an undo that the running game would have done. Accepted: the offer does not survive a reload.
- At most one tax payment from a new house stays with the player.
