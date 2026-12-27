## ADDED Requirements

### Requirement: Stereo loops are placed by the game

A stereo building loop SHALL play through the loop mixer and fade and lean with its place on screen, as a mono one does. A stereo loop SHALL play 3 dB below its cue's volume, level with a mono loop of the same file loudness.

#### Scenario: A stereo workshop fades and leans with its place
- **WHEN** the view moves from screen left of a stereo workshop to screen right of it
- **THEN** the loop is turned down by its place and moves from the right ear to the left

#### Scenario: A stereo loop plays at the level of a mono one
- **WHEN** a stereo and a mono loop have the same volume
- **THEN** the stereo one is played 3 dB down

### Requirement: Loops sound from their side of the screen

A placed building loop, mono or stereo, SHALL lean to the side of the screen its building is drawn on. The map is isometric, so that side follows column minus row, and a building straight up or down the screen SHALL be centred.

#### Scenario: A mono loop sounds from its side of the screen
- **WHEN** a mono loop plays up, down, right or left of the middle of the view
- **THEN** it is heard centred, centred, on the right and on the left

#### Scenario: A stereo loop leans to its side of the screen
- **WHEN** a stereo loop plays up, down, right or left of the middle of the view
- **THEN** it is centred, centred, leaning right and leaning left

### Requirement: The harbour is heard only at a harbour

The approved harbour scene SHALL ship as two ambient beds that add back to it: a shore bed (sea, wind, gulls), heard at every coast, and a harbour bed (voices, cooper, moorings, hull, ship's bell). The harbour bed SHALL be heard only where one of the player's operational ports or shipyards is seen: at the shore bed's gain for the shore around that building, turned down by the screen rule for the best placed tile it covers, so zooming out leaves it behind. It takes -28 dB to start and it stops below -48 dB. A building site, a burning building, ruins or a rival's port MUST NOT count. The bed SHALL glide to its gain by at most 0.5 per second. Its voices and hammering are work: while the game is paused the harbour bed SHALL fade out with the workshops, and back when the game runs again.

#### Scenario: An empty shore has no harbour
- **WHEN** the view is on a coast with no port or shipyard in it
- **THEN** the shore bed plays and the harbour bed does not

#### Scenario: A working port or shipyard brings in the harbour
- **WHEN** an operational port or shipyard is in the middle of the view at zoom 1
- **THEN** the harbour bed plays at the shore bed's gain

#### Scenario: A site, a fire, ruins or a rival's port is no harbour
- **WHEN** the only building in view is a site, is burning, is ruins, belongs to a rival or is no harbour
- **THEN** the harbour bed does not play

#### Scenario: The harbour is heard by where it is on screen
- **WHEN** a port is in the middle of the view, lower down, and far off screen
- **THEN** it is heard in full, quieter and not at all

#### Scenario: Zooming out leaves the harbour behind
- **WHEN** the player zooms out to 0.25 over a port
- **THEN** the harbour bed stops

#### Scenario: The harbour comes and goes without a jump
- **WHEN** a port is finished or demolished, or the view pans to or from one
- **THEN** the harbour bed's gain changes by no more than its glide each tick

#### Scenario: A paused game quietens the harbour
- **WHEN** the game is paused beside a working port
- **THEN** the harbour bed goes silent and the shore bed plays on, and the harbour bed returns when the game runs again

#### Scenario: The shipped bindings name the harbour bed
- **WHEN** the shipped bindings are loaded
- **THEN** they name the harbour bed, and its file is bundled

#### Scenario: The shore bed holds nothing of the quay
- **WHEN** the two beds are rendered
- **THEN** the ship's bell is heard in the harbour bed and not in the shore bed

### Requirement: Loops of one sound start apart

Building loops that share a file SHALL start at different places in it, so they are not heard in step.

#### Scenario: Two workshops of one kind start apart
- **WHEN** two workshops of one sound play
- **THEN** their loops are more than a quarter of the loop apart

### Requirement: The placement sound is loaded ahead

The `buildingPlaced` takes SHALL be read and converted off the main thread when the audio stack starts, so the first placement does not stall.

#### Scenario: A preloaded one-shot is read before its first cue
- **WHEN** the audio stack preloads a one-shot
- **THEN** its samples are ready before any cue asks for them

## MODIFIED Requirements

### Requirement: Procedural sounds are generated in the repository

Every sound the project authors itself SHALL come from a recipe in `scripts/audio/`, rendered by `make audio` into an IMA4 `.caf` file under `Resources/Audio/`, mono or stereo. Rendering MUST be deterministic: on any machine, the same recipes SHALL produce byte-identical files, so the generator MUST NOT depend on platform maths libraries or unseeded randomness. Each rendered sound SHALL be brought to its bus's level: mono one-shots on the `sfx` bus by the RMS of their loudest 50 ms, and `loop` and `ambient` sounds by their overall RMS. A stereo one-shot SHALL keep the level its recipe was approved at, matched by its cue's volume. No sample MAY exceed 0.95 of full scale. A generated sound's manifest entry SHALL name the generator as its author and source, under the CC0 license.

#### Scenario: Regenerating reproduces the committed sounds
- **WHEN** `make audio-check` renders every recipe
- **THEN** each result is byte-identical to the committed file, and the check exits 0

#### Scenario: A stale sound fails the check
- **WHEN** a recipe changes and its committed file is not regenerated
- **THEN** `make audio-check` names that file and exits non-zero

#### Scenario: Generated sounds open on Apple platforms
- **WHEN** CityAudio opens each bundled sound with `AVAudioFile`
- **THEN** every file opens with at least one frame

### Requirement: One-shots don't cut off long sounds

A one-shot SHALL play on the next node of its bus's pool, in rotation, that is not still playing. When every node is still playing, it SHALL take the node that finishes soonest among those playing a cue of 2 seconds or less, and only when every node plays a longer cue SHALL it take the one that finishes soonest.

#### Scenario: A free node is used
- **WHEN** node 0 is still playing and node 1 is free, and the rotation is at node 0
- **THEN** the one-shot plays on node 1

#### Scenario: A long peal is not cut off
- **WHEN** every node is busy, node 0 with a 4-second peal ending in 3 seconds and nodes 1–3 with short clinks ending later than that
- **THEN** the one-shot takes the short clink that ends soonest, and the peal plays on
