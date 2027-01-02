import { buildingSprites } from "../../generated/buildings";
import { decorIcons, type decorIconsKey } from "../../generated/decorIcons";
import type { BuildingArt } from "../BuildingSprite/BuildingSprite";

/** What a build tile shows: a building's sprite, or `decor:` and the piece's HUD icon. */
export type TileArt = BuildingArt | `decor:${decorIconsKey}`;

export function tileArtSource(art: TileArt): string {
  return art.startsWith("decor:") ? decorIcons[art.slice("decor:".length) as decorIconsKey] : buildingSprites[art as BuildingArt];
}
