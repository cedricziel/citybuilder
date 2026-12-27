## Why

The game's sound is thin: workshop loops of 3 to 4 seconds that repeat, everything mono, nine loops shared by 23 workshop kinds, and ambience that ignores zoom, the town and night. A study made a smithy, a harbour and a building being set down as long 48 kHz stereo sounds, still made entirely from code. The owner heard them and judged them better. Canvas: https://claude.ai/artifact/UrdrLchiaJ324hobKzj9yc

## What Changes

The rollout has three steps. This change builds step 1; steps 2 and 3 are planned here and get their own tasks and specs when they start.

1. **The three approved sounds.** The smithy replaces `loop/forge.caf` (smelter and toolsmith), the harbour replaces `ambient/coast.caf` and adds `ambient/harbour.caf`, and the set-down takes replace `ui/place-thunk*.caf`. Playback learns to place stereo loops, start loops of one sound apart, and read the placement takes ahead.
2. **The other workshops** as long stereo loops, with more distinct voices than today's nine.
3. **Ambience** by zoom, place and night.

## Decisions

- The approved sounds keep their recipes' numbers and seeds. `scripts/audio/exact.py` supplies the FFT and elementary functions so renders are bit-exact on every machine.
- The files stay IMA4, like the rest of the audio. A 48 kHz stereo second costs about 51 KB, against 23 KB for a 44.1 kHz mono second.
- Loops lean to their side of the isometric screen. The environment node's listener faces up the screen, which also corrects the mono loops.
- Apple's environment node places only mono sources, so the game sets a stereo loop's distance fade and balance itself, with the node's inverse distance law.
- Levels stay where they were: stereo loops play 3 dB down, as the mixer already does to mono ones, and the set-down cue's volume drops from 0.8 to 0.6.
- The approved harbour is split, so no empty shore claims people or ships: the sea, wind and gulls are the coast bed, and the rest is a harbour bed heard only near the player's working port or shipyard. Near means within 6 tiles of the view's centre, fading out at 12. The two add back to the approved scene.

## Estimates for steps 2 and 3

These are estimates, not measurements. Step 2 at about 1.2 MB a loop: 10 to 15 new loops add 12 to 18 MB to the app. Step 3: 3 to 6 MB. Rendering time grows with each long loop; the harbour takes about a minute.

## Impact

- Spec: `audio-playback`.
- Code: `scripts/audio/` (`rich.py`, `exact.py`, stereo CAF), CityAudio loop playback, `Resources/Audio`.
- Open drafts #564, #565 and #588 edit some of the same files (`sounds.py`, the manifest, `EngineCuePlayer`, `EntityLoopMixer`, `AmbientScene`); whichever merges second needs a rebase.
