## ADDED Requirements

### Requirement: A busy town stays under the music

Each playing building loop SHALL play at its bound volume times a shared gain of `max(1, n)^(-1/3)`, where `n` is the sum over the playing loops of the square of the share of each that arrives at the listener. A loop arrives whole within the reference distance of the spatial settings and fades with distance beyond it, as the environment node attenuates it; a loop that isn't spatialized arrives whole. A loop that already plays SHALL glide to a new gain, without a step.

#### Scenario: Eight loops close together stay under the music
- **WHEN** the eight loudest loops that can play at once are all beside the listener
- **THEN** their power added up is at least 1.5 dB below the music

#### Scenario: One workshop alone plays at its own volume
- **WHEN** one building loop plays
- **THEN** it plays at its bound volume

#### Scenario: Distant workshops barely turn down a near one
- **WHEN** one loop is beside the listener and seven are beyond the maximum distance
- **THEN** the near one plays at more than 95 % of its bound volume

#### Scenario: A loop joins or leaves
- **WHEN** a loop starts or stops while others play
- **THEN** the others move to their new level in small steps over the loop fade
