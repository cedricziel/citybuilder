## REMOVED Requirements

### Requirement: Asset-presence validation at startup

**Reason**: No app ever ran the check, and a test finds missing art before the merge, at no cost at launch.
**Migration**: `Every catalogued sprite has art`.

## ADDED Requirements

### Requirement: Every catalogued sprite has art

Every sprite name the catalog declares SHALL have a PNG of that name, matching by case, in the atlas it is drawn from. A test SHALL compare the catalog with the committed files, so missing art fails CI. The apps MUST NOT check at launch; a sprite missing from a build draws the placeholder, per `rendering-2_5d`.

#### Scenario: Missing art fails the tests
- **WHEN** the catalog declares `building-not-real` and no atlas holds `building-not-real.png`
- **THEN** the check reports that name

#### Scenario: The committed art is complete
- **WHEN** the check runs on the repository
- **THEN** it reports no name

## MODIFIED Requirements

### Requirement: Ship sprite inventory
The sprite catalog SHALL declare exactly 16 ship sprite entries: the cross product of facings `{n, ne, e, se, s, sw, w, nw}` and frames `{0, 1}`. Every declared ship sprite MUST have its PNG in `Kit.atlas` (verified by `Every catalogued sprite has art`).

#### Scenario: All 16 ship sprites declared
- **WHEN** the sprite catalog is enumerated
- **THEN** there are exactly 16 entries matching the pattern `ship-<facing>-<frame>` covering every (facing, frame) pair

#### Scenario: Every declared ship sprite resolves
- **WHEN** the catalog is compared with the committed art
- **THEN** every declared `ship-<facing>-<frame>` has a PNG in `Kit.atlas`
