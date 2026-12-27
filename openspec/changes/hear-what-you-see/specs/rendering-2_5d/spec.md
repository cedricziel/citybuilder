## ADDED Requirements

### Requirement: Camera view callback

`IsoWorldScene` SHALL accept a `cameraListener: ((CameraView) -> Void)?` callback, fired from inside the scene's per-frame tick with the camera and the view's size. It SHALL fire only when the view changed since the last call, at most ten times a second. When the callback is nil, the scene MUST NOT do any listener bookkeeping.

#### Scenario: A moving view is pushed at most ten times a second
- **WHEN** the camera moves on every frame for a second
- **THEN** the callback is invoked about ten times

#### Scenario: A resting view is pushed once
- **WHEN** the camera stays where it is for several seconds
- **THEN** the callback is invoked once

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
