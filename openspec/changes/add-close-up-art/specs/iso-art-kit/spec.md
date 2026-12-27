## ADDED Requirements

### Requirement: Close-up art is a separate set

4x art SHALL be a separate set that loads only while the camera is zoomed in, off the main thread, and SHALL ship only after frame time and memory are measured on a small iPhone. The `@2x` atlas SHALL remain what the game draws otherwise.

#### Scenario: Far out draws 2x

- **WHEN** the camera is at zoom 1 or farther out
- **THEN** no 4x texture is drawn
