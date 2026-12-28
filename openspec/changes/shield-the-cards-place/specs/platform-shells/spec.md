## ADDED Requirements

### Requirement: A card taken off by a banner leaves its place dead for a moment

On an iPhone in portrait, for 1 second after a banner takes the open First steps card off, a tap where the card stood MUST NOT reach the map, and each such tap SHALL start that second again. The banner and the thumb bar SHALL keep their taps. With VoiceOver on there SHALL be no such dead place.

#### Scenario: A tap where the card stood
- **WHEN** a banner takes the open card off and the player taps below the banner, where the card was, within 1 second
- **THEN** nothing is placed or inspected on the map

#### Scenario: A folded card leaves no dead place
- **WHEN** the player folds the card while a banner shows and taps where it stood
- **THEN** the tap reaches the map

### Requirement: The First steps card stays away between two banners
Where a banner takes the First steps card's place and another banner is about to follow it, the card SHALL stay away until the last of them has gone. A paused game, where the next banner does not come, SHALL show the card.

#### Scenario: The card stays away between two banners
- **WHEN** the first of two waiting banners hides on an upright iPhone where the card and a banner don't both fit
- **THEN** the card does not show before the second banner, and comes back after it
