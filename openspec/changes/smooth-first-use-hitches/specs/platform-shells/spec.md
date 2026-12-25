## REMOVED Requirements

### Requirement: HUD good icons load from the bundled atlas

**Reason**: Reading an icon back from a texture can crash the renderer while it draws.
**Migration**: "HUD icons load from shipped images" replaces it.

## ADDED Requirements

### Requirement: HUD icons load from shipped images

The HUD SHALL show the icons of goods, buildings and the ship from images shipped with the game, copies of the @2x atlas sprites. The SF Symbol fallback MUST appear only when there is no image.

#### Scenario: Every good and building has its icon
- **WHEN** the HUD asks for the icon of any good or building
- **THEN** it gets the shipped image, not the symbol

#### Scenario: A new good or building has no image
- **WHEN** a good or building is added without its shipped image
- **THEN** the package's tests fail until the image is added
