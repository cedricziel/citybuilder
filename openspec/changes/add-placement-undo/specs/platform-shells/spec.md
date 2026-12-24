# Spec Delta

## ADDED Requirements

### Requirement: Undo after placing

On iPhone and iPad, a pill above the build controls SHALL offer the offered step for undo, naming what was built and the money an undo gives back; a road swipe is one step with its tile count. On the Mac, Edit > Undo and ⌘Z SHALL take the step back, and there is no pill. Apple TV has its own gesture and label (`tv-remote-controls`). The offer SHALL last ten seconds of play: time the game stands still does not count.

The pill SHALL give way to a pending placement, a demolish question, a tile menu and the order board; on iPhone also to the stocks, the callout and the open First steps card, which share its place there. It SHALL sit above the rejection banner and the tray, so that they move it up instead of being covered. Its button SHALL take touches on at least 44 points of height. VoiceOver SHALL hear each step once, after a swipe has ended.

While the game is paused, a tapped undo waits: the pill SHALL say that the building goes on resume and offer no button. A placement queued while paused SHALL hide the older offer.

The pill's text SHALL NOT be cut. Where the full text does not fit, it SHALL drop the tile count, and after that show the undo arrow and "Undo" alone, on at least 44 by 44 points. VoiceOver SHALL read the full text.

#### Scenario: A placement offers an undo

- **WHEN** the player places a lumberjack hut on iPhone
- **THEN** the pill names it and its price

#### Scenario: The button takes the placement back

- **WHEN** the pill's button is tapped
- **THEN** the hut is gone, the money is back and so is the pill

#### Scenario: A road swipe is one step

- **WHEN** a swipe builds three road tiles
- **THEN** the pill counts them as one step and one undo removes all three

#### Scenario: A narrow pill shortens its text

- **WHEN** a road swipe is offered beside the tool strip and the minimap of a landscape iPhone
- **THEN** the pill shows the longest of its three forms that fits

#### Scenario: The pill stays ten seconds of play

- **WHEN** the game runs for ten seconds after a placement
- **THEN** the pill is gone

#### Scenario: Paused time does not count

- **WHEN** the game stands paused for longer than ten seconds
- **THEN** the pill is still there

#### Scenario: An undo tapped while paused waits for the resume

- **WHEN** the button is tapped while the game is paused
- **THEN** the pill says the building goes on resume, and on resume it goes

#### Scenario: A placement queued while paused hides the older offer

- **WHEN** another building is placed while the game is paused
- **THEN** there is no pill for the older one

#### Scenario: The pill gives way

- **WHEN** ✓ and ✗, a demolish question, the stocks, the order board or the First steps card show on iPhone
- **THEN** there is no pill

#### Scenario: An iPad placement offers an undo

- **WHEN** the player places a lumberjack hut on iPad
- **THEN** the pill names it and its button takes it back

#### Scenario: The iPad pill stays beside panels elsewhere

- **WHEN** the First steps card, the stocks or the callout show on iPad
- **THEN** the pill is still there, and a demolish question or the order board hides it

#### Scenario: VoiceOver hears the offer once

- **WHEN** a road swipe ends and the game goes on
- **THEN** one announcement was made

#### Scenario: ⌘Z takes the placement back

- **WHEN** the Mac player chooses Edit > Undo after a placement
- **THEN** the building is gone and there is no redo

#### Scenario: ⌘Z ends with the offer

- **WHEN** ten seconds of play have passed
- **THEN** Edit > Undo has nothing to take back
