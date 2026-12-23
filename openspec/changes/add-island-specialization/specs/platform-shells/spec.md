## ADDED Requirements

### Requirement: Island climate in the status pill
The caption above the island name in the status pill SHALL name the current island's climate: "Temperate island" or "Tropical island" ("Gemäßigte Insel", "Tropische Insel" in German), on the player's islands and on rivals'. On an island whose profile lets every garden grow, the caption SHALL stay "Island".

#### Scenario: Pill caption names the climate
- **WHEN** the camera is on a tropical island of a new archipelago game
- **THEN** the pill's island caption reads "Tropical island"

#### Scenario: Pill caption stays plain where climate does nothing
- **WHEN** a single-island game starts, or an archipelago save from before island profiles is loaded
- **THEN** the pill's island caption reads "Island"

### Requirement: Island profile in the stocks tray
The stocks tray SHALL show one line under its header describing the current island's profile. On an island whose profile lets every garden grow there SHALL be no such line. Otherwise it SHALL join with " · ": the grain and pasture yields ("Grain 125% · Wool 75%"), whether the player's culture's raw luxury can grow in this island's climate ("Hops: can grow" or "Hops: can't grow"), "Ore" or "No ore", and "Rich forest", "Some forest" or "Sparse forest".

#### Scenario: Tray line on a tropical home
- **WHEN** a Northern European player opens the stocks tray on a home island with grain and pasture at 100%, ore and 12% forest
- **THEN** the tray's profile line reads "Grain 100% · Wool 100% · Hops: can't grow · Ore · Some forest"

#### Scenario: Tray line on a single island
- **WHEN** the player opens the stocks tray in a single-island game
- **THEN** the tray shows no profile line

#### Scenario: Equal profiles in different climates read differently
- **WHEN** a Northern European player opens the stocks tray on a temperate island and on a tropical island whose profiles are equal
- **THEN** the first line says "Hops: can grow" and the second "Hops: can't grow"

### Requirement: Soil in the count capsule and inspector
While a crop building's ghost stands where it could be placed, the count capsule SHALL read "Soil N%" with N the yield of its crop family there, neutral at 100% and above and amber below. The inspector of a crop building SHALL show "Soil here: N%".

#### Scenario: Soil capsule on poor ground
- **WHEN** a grain farm ghost could be placed on an island with a grain yield of 75%
- **THEN** the capsule reads "Soil 75%" in the amber tone

#### Scenario: Soil capsule on good ground
- **WHEN** a grain farm ghost could be placed on an island with a grain yield of 125%
- **THEN** the capsule reads "Soil 125%" in the neutral tone

#### Scenario: Inspector shows soil
- **WHEN** the player inspects a grain farm on an island with a grain yield of 75%, and a farm on the same island
- **THEN** the inspector lists "Soil here: 75%" for the grain farm and "Soil here: 100%" for the farm

### Requirement: Climate and ore rejection messages
A placement rejected with `wrongClimate` SHALL show "<building> needs a <climate> island." and one rejected with `noOre` SHALL show "There is no ore under this island.", both in the player's language.

#### Scenario: Hop garden climate message
- **WHEN** a hop garden placement is rejected with `wrongClimate`
- **THEN** the HUD message reads "Hop garden needs a temperate island."

#### Scenario: No ore message
- **WHEN** a mine placement is rejected with `noOre`
- **THEN** the HUD message reads "There is no ore under this island."

### Requirement: Market panel offers the luxury import
The market section of a player town center's inspector SHALL decide which goods can be bought or sold, and which were traded this season, from the limits in force for the player, a luxury import included, not from the good's pack terms.

#### Scenario: Imported luxury has Buy buttons
- **WHEN** a Northern European player in a new archipelago game with $500 opens the market of a town center with room for beer
- **THEN** the beer row reads "Beer — buy $32 (12 left) · sell $8 (20 left)" and offers Buy 1 and Buy 5

#### Scenario: No import, no Buy buttons
- **WHEN** a Northern European player opens the market in a single-island game
- **THEN** the beer row offers no Buy button
