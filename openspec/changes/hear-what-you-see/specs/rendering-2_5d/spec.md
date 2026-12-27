## ADDED Requirements

### Requirement: Camera view callback

`IsoWorldScene` SHALL accept a `cameraListener: ((CameraView) -> Void)?` callback, fired from inside the scene's per-frame tick with the camera and the view's size. It SHALL fire when the view changed since the last call, at most ten times a second, and once a second while the view rests, so a listener shared by two maps cannot stay wrong. A map that is only a picture, as the title screen's is, MUST NOT fire it. When the callback is nil, the scene MUST NOT do any listener bookkeeping.

#### Scenario: A moving view is pushed at most ten times a second
- **WHEN** the camera moves on every frame for a second
- **THEN** the callback is invoked about ten times

#### Scenario: A resting view is pushed again once a second
- **WHEN** the camera stays where it is for three seconds
- **THEN** the callback is invoked three times

#### Scenario: A map that is only a picture reports nothing
- **WHEN** the title's map and the game's map share a listener
- **THEN** only the game's view reaches it

#### Scenario: Callback receives the camera and the view's size
- **WHEN** the callback fires
- **THEN** it receives the current camera and the scene's size

#### Scenario: No callback means no work
- **WHEN** `cameraListener` is nil and is set later
- **THEN** the first tick after that pushes at once

## REMOVED Requirements

### Requirement: Camera listener callback
**Reason**: Replaced by "Camera view callback".
**Migration**: The callback takes a `CameraView` instead of a `TileCoordinate`.
