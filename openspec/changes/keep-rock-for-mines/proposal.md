## Why

World generation puts a mine site near every town center, often a rock outcrop of only 3×3 tiles. Until Mining is researched nothing says what it is for, and every building may stand on it (#492). A player who builds over it finds no place for a mine later, so there are no tools, no merchants and no Renaissance. The market sells no tools, and the game doesn't say what went wrong.

In an island game it also hides the reason to sail: a house asks for the luxury only when it has tools.

## What Changes

- Rock is kept for mines. Every other building is refused there, for the player and for rivals, except roads and the buildings that stand on the shore: a rocky coast may hold the only port site.
- The refusal says "Rock is kept for mines" / "Fels ist für Minen reserviert". On iPhone and iPad it shows beside the waiting building, before it is confirmed. On the Mac and Apple TV the tool strip says it while the preview is over rock, before the click.
- Buildings that already stand on rock stay and keep working. Saves don't change. Houses there still move up to the next tier. After a fire or a demolition, the rock can't be built on again.

Not covered: buildings can still ring the rock and cut it off from the road. The rock stays visible, and demolishing one of them opens the way.

## Capabilities

### New Capabilities
- (none)

### Modified Capabilities
- `buildings-and-construction`: "Rock is kept for mines".
- `platform-shells`: "Rock rejection message".

## Impact

- **CityCore**: one condition in `World.siteRejection` and one `PlacementRejection` case.
- **CityUI**: one text in two languages, and the tool strip's warning.
- **Balance**: towns lose rock as building ground, rivals too. The rival sweep passes, and the Renaissance of the other games comes at the same time (Normal year 5.35 against 5.25, Hard 6.30 against 6.25). In island games the scripted player keeps as many merchants as before. A town that never sails can miss the 40 merchants for steam power by a few people, though: on 2 of 30 seeds it stays below. With the Printing Press at 9,000 knowledge (`steady-the-merchants` D7) none of the 30 does, so the two changes ship together.
