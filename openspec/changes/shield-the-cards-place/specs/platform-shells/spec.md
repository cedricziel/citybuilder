## ADDED Requirements

### Requirement: A card taken off by a banner leaves its place dead for a moment

On an iPhone in portrait, for 1 second after a banner takes the open First steps card off, a tap where the card stood MUST NOT reach the map, and each such tap SHALL start that second again. The banner and the thumb bar SHALL keep their taps. With VoiceOver on there SHALL be no such dead place.

#### Scenario: A tap where the card stood
- **WHEN** a banner takes the open card off and the player taps below the banner, where the card was, within 1 second
- **THEN** nothing is placed or inspected on the map

#### Scenario: A folded card leaves no dead place
- **WHEN** the player folds the card while a banner shows and taps where it stood
- **THEN** the tap reaches the map
