# Keep audio from closing the app

## Why

A player node's `play()` on an engine that does not run throws an Objective-C exception, which
closes the app. The game paused and stopped the engine from the main thread and from the
interruption's thread, so it could do so between the node queue's check and its `play()` (#899).

## What Changes

- The engine's pause and stop wait their turn on the node queue. The caller does not wait.
- A start still runs at once, and drops a pause or stop that has not had its turn.
- A node's way to the output is looked at before its engine, so the engine's check is the last
  thing before `play()`.
- Leaving the app keeps it awake until the pause has run.

The system stops the engine by itself on a change of output. No queue of ours covers that: a
`play()` can still fall between the check and the system's stop.

## Capabilities

- `audio-playback`
