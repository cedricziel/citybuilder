import { buildingSprites } from "../../generated/buildings";
import { decorSprites, type decorSpritesKey } from "../../generated/decor";
import type { BuildingArt } from "../BuildingSprite/BuildingSprite";

/** What a build tile shows: a building's sprite, or `decor:` and a sprite of `Resources/Decor.atlas`. */
export type TileArt = BuildingArt | `decor:${decorSpritesKey}`;

export function tileArtSource(art: TileArt): string {
  return art.startsWith("decor:") ? decorSprites[art.slice("decor:".length) as decorSpritesKey] : buildingSprites[art as BuildingArt];
}
