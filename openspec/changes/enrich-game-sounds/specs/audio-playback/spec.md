## ADDED Requirements

### Requirement: Stereo loops are placed by the game

A stereo loop MUST NOT be routed into the environment node's spatialization, which leaves stereo sources unplaced. It SHALL play through its bus's mixer, and a stereo building loop SHALL fade with distance by the environment node's inverse distance law and lean toward its building's side of the screen. A stereo loop SHALL play 3 dB below its cue's volume, level with a mono loop of the same file loudness.

#### Scenario: A stereo loop stays off the environment node
- **WHEN** a building loop with a stereo file starts with spatial audio enabled
- **THEN** its player feeds the loop mixer, while a mono one feeds the environment node

#### Scenario: A stereo workshop fades and leans with its place
- **WHEN** the listener moves from screen left of a stereo workshop to screen right of it
- **THEN** the loop is turned down by its distance and moves from the right ear to the left

#### Scenario: A stereo loop plays at the level of a mono one
- **WHEN** a stereo and a mono loop have the same volume
- **THEN** the stereo one is played 3 dB down

### Requirement: Loops sound from their side of the screen

A spatialized building loop, mono or stereo, SHALL lean to the side of the screen its building is drawn on. The map is isometric, so that side follows column minus row: the environment node's listener SHALL face up the screen, and a building straight up or down the screen SHALL be centred.

#### Scenario: A mono loop sounds from its side of the screen
- **WHEN** a mono loop plays up, down, right or left of the listener on screen
- **THEN** it is heard centred, centred, on the right and on the left

#### Scenario: A stereo loop leans to its side of the screen
- **WHEN** a stereo loop plays up, down, right or left of the listener on screen
- **THEN** it is centred, centred, leaning right and leaning left

### Requirement: The harbour is heard only at a harbour

The approved harbour scene SHALL ship as two ambient beds that add back to it: a shore bed (sea, wind, gulls), heard at every coast by the share of water around the listener, and a harbour bed (voices, cooper, moorings, hull, ship's bell). The harbour bed SHALL be heard only near one of the player's operational ports or shipyards: at the shore bed's gain within 6 tiles of the listener, fading to silence at 12, measured to the nearest tile the building covers. A building site, a burning building, ruins or a rival's port MUST NOT count. The bed SHALL glide to its gain as the other beds do. Its voices and hammering are work: while the game is paused the harbour bed SHALL fade out with the workshops, and back when the game runs again.

#### Scenario: An empty shore has no harbour
- **WHEN** the listener is on a coast with no port or shipyard near
- **THEN** the shore bed plays and the harbour bed does not

#### Scenario: A working port or shipyard brings in the harbour
- **WHEN** the listener is by an operational port or shipyard
- **THEN** the harbour bed plays at the shore bed's gain

#### Scenario: A site, a fire, ruins or a rival's port is no harbour
- **WHEN** the only building nearby is a site, is burning, is ruins, belongs to a rival or is no harbour
- **THEN** the harbour bed does not play

#### Scenario: The harbour fades with distance
- **WHEN** the nearest harbour is 6, 9 and 12 tiles away
- **THEN** it is heard in full, at half and not at all

#### Scenario: The harbour comes and goes without a jump
- **WHEN** a port is finished or demolished, or the view pans to or from one
- **THEN** the harbour bed's gain changes by no more than the beds' glide each tick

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
