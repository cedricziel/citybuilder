import { GoodIcon, type Good } from "../GoodIcon/GoodIcon";
import { Icon } from "../Icon/Icon";
import { Parchment } from "../Parchment/Parchment";
import "./BuildDrawer.css";
import { retina } from "../retina";
import { tileArtSource, type TileArt } from "./tileArt";

export interface DrawerTile {
  /** Palette name as in `BuildingKind.displayName`: "House", "Lumberjack", "Grain Farm". */
  label: string;
  /** The building's or decoration's sprite, drawn as its icon. */
  art: TileArt;
  /** Price in dollars, the caption of an unlocked tile: "$120". */
  cost: number;
  /**
   * The tech the building waits on. Set, the tile is locked: a lock glyph,
   * half opacity, disabled, and the caption reads "Needs Mining" instead of the price.
   */
  needs?: string;
  /**
   * The island a garden grows on, when it cannot grow on the one in view: the caption reads
   * "On Kelpwall" in place of the price, without its dark label. The tile can still be picked.
   */
  growsOn?: string;
  /** The good its recipe makes first, drawn as a badge in the top-trailing corner. Omit for no recipe (house, road, forester). */
  makes?: Good;
}

export interface BuildDrawerProps {
  /** The open category: "Town", "Gather", "Craft" or "Decor" ("Deko"). */
  category: string;
  /** The category's buildings or decorations, in palette order. */
  tiles: DrawerTile[];
  /** Label of the armed tile: an accent outline. */
  armed?: string;
  /** Grid columns: 3 on iPad and Mac, 4 on iPhone and in the portrait dock. Default 3. */
  columns?: 3 | 4;
  /** Tile width: 92 on iPad and Mac, 78 on iPhone. Default 92. */
  tileWidth?: 78 | 92;
  onSelect?: (label: string) => void;
  onClose?: () => void;
}

/** A drawer tile's caption: its price, the tech it waits on, or where its garden grows. */
export function drawerCaption(tile: DrawerTile): string {
  if (tile.needs) return `Needs ${tile.needs}`;
  return tile.growsOn ? `On ${tile.growsOn}` : `$${tile.cost.toLocaleString("en-US")}`;
}

/**
 * The open build category's drawer next to the build rail: a glass panel with
 * the category's name and a grid of tiles, each with the building's sprite,
 * its name and its price, or the tech that unlocks it.
 */
export function BuildDrawer({ category, tiles, armed, columns = 3, tileWidth = 92, onSelect, onClose }: BuildDrawerProps) {
  return (
    <Parchment radius={12} padding={10} className="cb-drawer">
      <div className="cb-drawer__header">
        <span className="cb-headline cb-parchment-title">{category}</span>
        <button type="button" className="cb-drawer__close" aria-label="Close" onClick={onClose}>
          <Icon name="xmark" size={12} />
        </button>
      </div>
      <div className="cb-drawer__grid" style={{ gridTemplateColumns: `repeat(${columns}, ${tileWidth}px)` }}>
        {tiles.map((tile) => {
          const locked = Boolean(tile.needs);
          const elsewhere = locked ? undefined : tile.growsOn;
          const classes = [
            "cb-drawer__tile",
            armed === tile.label ? "cb-drawer__tile--armed" : "",
            locked ? "cb-drawer__tile--locked" : "",
            elsewhere ? "cb-drawer__tile--elsewhere" : "",
          ]
            .filter(Boolean)
            .join(" ");
          return (
            <button
              type="button"
              key={tile.label}
              className={classes}
              disabled={locked}
              aria-label={locked ? `${tile.label}, locked` : elsewhere ? `${tile.label}, on ${elsewhere}` : tile.label}
              onClick={() => onSelect?.(tile.label)}
            >
              {tile.makes ? (
                <span className="cb-drawer__badge">
                  <GoodIcon good={tile.makes} size={14} />
                </span>
              ) : null}
              <span className="cb-drawer__art">
                <img {...retina(tileArtSource(tile.art))} alt="" />
              </span>
              <span className="cb-drawer__name">
                {locked ? <Icon name="lock.fill" size={9} /> : null}
                <span>{tile.label}</span>
              </span>
              <span className="cb-drawer__caption">{drawerCaption(tile)}</span>
            </button>
          );
        })}
      </div>
    </Parchment>
  );
}

/** The Gather drawer of a young medieval town: Mining and Cultivation not yet researched. */
export const gatherDrawerTiles: DrawerTile[] = [
  { label: "Lumberjack", art: "lumberjack-hut", cost: 80, makes: "wood" },
  { label: "Forester", art: "forester", cost: 60 },
  { label: "Farm", art: "farm", cost: 60, makes: "food" },
  { label: "Grain Farm", art: "grain-farm", cost: 60, makes: "grain" },
  { label: "Sheep Farm", art: "sheep-farm", cost: 60, needs: "Weaving", makes: "wool" },
  { label: "Mine", art: "mine", cost: 120, needs: "Mining", makes: "ore" },
  { label: "Hop Garden", art: "hop-garden", cost: 60, needs: "Cultivation", makes: "hops" },
];

/** The Decor drawer: eight pieces, none locked, in the game's order. */
export const decorDrawerTiles: DrawerTile[] = [
  { label: "Paving", art: "decor:paving-c0", cost: 10 },
  { label: "Tree", art: "decor:tree", cost: 25 },
  { label: "Hedge", art: "decor:hedge-c5", cost: 15 },
  { label: "Flower bed", art: "decor:bed-c0", cost: 20 },
  { label: "Lamp", art: "decor:lamp", cost: 30 },
  { label: "Bench", art: "decor:bench-s", cost: 20 },
  { label: "Statue", art: "decor:statue", cost: 600 },
  { label: "Fountain", art: "decor:fountain-operational-0", cost: 400 },
];

/** A town's culture: it draws the tree, lamp, statue and fountain its own way. */
export type DecorCulture = "mediterranean" | "east-asian" | "middle-eastern";

/** `tiles` as a town of `culture` shows them. Paving, hedge, bed and bench are the same everywhere. */
export function decorTilesFor(culture: DecorCulture, tiles: DrawerTile[] = decorDrawerTiles): DrawerTile[] {
  const own: Partial<Record<TileArt, TileArt>> = {
    "decor:tree": `decor:tree-${culture}`,
    "decor:lamp": `decor:lamp-${culture}`,
    "decor:statue": `decor:statue-${culture}`,
    "decor:fountain-operational-0": `decor:fountain-${culture}-operational-0`,
  };
  return tiles.map((tile) => ({ ...tile, art: own[tile.art] ?? tile.art }));
}

/** The same drawer in German, under "Deko". */
export const germanDecorDrawerTiles: DrawerTile[] = decorDrawerTiles.map((tile, index) => ({
  ...tile,
  label: ["Pflaster", "Baum", "Hecke", "Beet", "Laterne", "Bank", "Statue", "Brunnen"][index],
}));
