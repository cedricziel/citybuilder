## Why

On an upright iPhone a banner takes the First steps card's place where both don't fit (#839). The map is then under a finger that was on its way to the card, and the tap places or inspects something the player did not aim at.

## What Changes

- For 1 second after a banner takes the card off, a tap where the card stood does not reach the map.
- The banner, which moves up into that place, and the thumb bar keep their taps.
- With VoiceOver on there is no dead place.

## Capabilities

### Modified Capabilities

- `platform-shells`: a new requirement for the card's place.

## Impact

CityUI only. No saves, no simulation.
