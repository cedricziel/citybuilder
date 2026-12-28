import type { CSSProperties } from "react";
import { buildingSprites, type buildingSpritesKey } from "../../generated/buildings";
import { buildingFootprints } from "../../generated/buildingFootprints";
import { buildingLights } from "../../generated/lights";
import { buildingLooks } from "../../generated/looks";
import { buildingSnow } from "../../generated/snow";
import { buildingSnowPatches } from "../../generated/snowPatches";
import "./BuildingSprite.css";
import { retina } from "../retina";

/**
 * A building sprite, named as in `Resources/Kit.atlas` without the
 * `building-` prefix: `house`, `house-tier2`, `lumberjack-hut`, `port-n` ...
 */
export type BuildingArt = buildingSpritesKey;

/** Every building sprite the bundle carries, in atlas order. */
export const buildingArts = Object.keys(buildingSprites) as BuildingArt[];

/** The footprint in tiles, [columns along x, rows along y]: `town-center` is 3×3, `house` 2×2. */
export function buildingFootprint(building: BuildingArt): [number, number] {
  return buildingFootprints[building];
}

/** Whether the building has night-lights art (houses and the fired workshops). */
export function hasNightLights(building: BuildingArt): boolean {
  return building in buildingLights;
}

export interface BuildingSpriteProps {
  building: BuildingArt;
  /** Scale factor over the art's native @1x points. A sprite can be wider than its footprint, to fit its shadow. Default 1. */
  scale?: number;
  /**
   * Draw it at night: the scene's blue night tint over the sprite, and its
   * lit windows added on top where the building has lights art.
   */
  night?: boolean;
  /**
   * Draw it in winter: the snow overlay over the sprite, under the night tint. A house's further looks
   * have none, so winter always shows the first. The road is frozen ground instead of an overlay.
   */
  winter?: boolean;
  /** A house's look: the scene picks one of three by where the house stands. Default 0, the first. */
  look?: 0 | 1 | 2;
  style?: CSSProperties;
}

/** The game's art for one building, as the IsoKit render the game shows. */
export function BuildingSprite({ building, scale = 1, night = false, winter = false, look = 0, style }: BuildingSpriteProps) {
  const winterArt = winter ? buildingSnow[building] : undefined;
  const frozen = building === "road" ? winterArt : undefined;
  const snow = building === "road" ? undefined : winterArt;
  const patch = winter ? buildingSnowPatches[building] : undefined;
  const src = frozen ?? (snow ? undefined : buildingLooks[`${building}-v${look}`]) ?? buildingSprites[building];
  const alt = building.replace(/-/g, " ");
  if (!night && !snow) {
    return <img {...retina(src)} alt={alt} style={{ display: "block", zoom: scale, ...style }} />;
  }
  const lights = night ? buildingLights[building] : undefined;
  return (
    <span className="cb-building-sprite--layered" style={{ zoom: scale, ...style }}>
      <img {...retina(src)} alt={alt} />
      {snow ? <img className="cb-building-sprite__snow" {...retina(snow)} alt="" /> : null}
      {patch ? <img className="cb-building-sprite__snow" {...retina(patch)} alt="" /> : null}
      {night ? (
        <span className="cb-building-sprite__tint" style={{ maskImage: `url(${src})`, WebkitMaskImage: `url(${src})` }} />
      ) : null}
      {lights ? <img className="cb-building-sprite__lights" {...retina(lights)} alt="" /> : null}
    </span>
  );
}
