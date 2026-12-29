import type { CSSProperties } from "react";
import { drawerCaption, type DrawerTile } from "../BuildDrawer/BuildDrawer";
import { GoodIcon, type Good } from "../GoodIcon/GoodIcon";
import { Icon } from "../Icon/Icon";
import { Parchment } from "../Parchment/Parchment";
import "./BuildTray.css";
import { retina } from "../retina";
import { tileArtSource } from "../BuildDrawer/tileArt";

export type TrayCategory = "Town" | "Gather" | "Craft" | "Decor";

export interface TrayTile extends DrawerTile {
  category: TrayCategory;
  /** The first good the island lacks: its icon on a dark red badge replaces the output badge. */
  missing?: Good;
  /** The treasury cannot pay the price: it turns red. */
  unaffordable?: boolean;
}

export interface BuildTrayProps {
  /** Every visible building and decoration, category after category: Town, Gather, Craft, Decor. */
  tiles: TrayTile[];
  /** Label of the armed tile: a red outline. */
  armed?: string;
  /** `row`: over the dock in portrait. `column`: beside the rail in landscape. Default `row`. */
  orientation?: "row" | "column";
  /** A tile's width in points: `trayTileWidth(screenWidth)`. Default 84. */
  tileWidth?: number;
  /** Label of the tile at the leading edge: where the tray is scrolled to. Default the first. */
  leading?: string;
  onSelect?: (label: string) => void;
}

/**
 * A phone's tile width (`BuildTrayLayout.tileWidth` in CityUI): narrow enough
 * that at least 24pt of a fifth tile shows in portrait, 72 to 84.
 */
export function trayTileWidth(screenWidth: number): number {
  return Math.min(84, Math.max(72, Math.floor((screenWidth - 87) / 4)));
}

/** The category the rail highlights: the leading tile's. */
export function trayCategory(
  tiles: TrayTile[],
  leading?: string,
): TrayCategory | undefined {
  return (tiles.find((tile) => tile.label === leading) ?? tiles[0])?.category;
}

/**
 * The iPhone's build tray: every building and decoration in one scrolling row or column, with
 * a separator between categories. It stays open after a pick, so a second house
 * takes two taps. Each tile shows the sprite, name and price; a locked one the
 * tech that unlocks it. iPad, Mac and Apple TV use `BuildDrawer`.
 */
export function BuildTray({
  tiles,
  armed,
  orientation = "row",
  tileWidth = 84,
  leading,
  onSelect,
}: BuildTrayProps) {
  const shown = tiles.slice(
    Math.max(
      0,
      tiles.findIndex((tile) => tile.label === leading),
    ),
  );
  return (
    <Parchment
      radius={12}
      className={`cb-tray cb-tray--${orientation}`}
      style={{ "--cb-tray-tile": `${tileWidth}px` } as CSSProperties}
    >
      <div className="cb-tray__list">
        {shown.map((tile, index) => {
          const locked = Boolean(tile.needs);
          // A garden that grows elsewhere says nothing about this island's money or goods.
          const elsewhere = locked ? undefined : tile.growsOn;
          const missing = elsewhere ? undefined : tile.missing;
          const badge = locked ? undefined : (missing ?? tile.makes);
          const classes = [
            "cb-tray__tile",
            armed === tile.label ? "cb-tray__tile--armed" : "",
            locked ? "cb-tray__tile--locked" : "",
          ]
            .filter(Boolean)
            .join(" ");
          return (
            <span key={tile.label} className="cb-tray__cell">
              {index > 0 && shown[index - 1].category !== tile.category ? (
                <span className="cb-tray__separator" />
              ) : null}
              <button
                type="button"
                className={classes}
                aria-label={`${tile.label}, ${elsewhere ? `on ${elsewhere}` : drawerCaption(tile)}`}
                aria-pressed={armed === tile.label}
                aria-disabled={locked}
                onClick={() => !locked && onSelect?.(tile.label)}
              >
                <span className="cb-tray__art">
                  <img {...retina(tileArtSource(tile.art))} alt="" />
                </span>
                <span className="cb-tray__name">{tile.label}</span>
                <span
                  className={
                    locked || elsewhere
                      ? "cb-tray__lock"
                      : `cb-tray__price ${tile.unaffordable ? "cb-tray__price--short" : ""}`
                  }
                >
                  {locked ? tile.needs : drawerCaption(tile)}
                </span>
                {locked ? (
                  <span className="cb-tray__badge">
                    <Icon name="lock.fill" size={12} />
                  </span>
                ) : badge ? (
                  <span
                    className={`cb-tray__badge ${missing ? "cb-tray__badge--missing" : ""}`}
                  >
                    <GoodIcon good={badge} size={14} />
                  </span>
                ) : null}
              </button>
            </span>
          );
        })}
      </div>
    </Parchment>
  );
}

/** A young medieval town short of planks: the tiles every phone preview starts from. */
export const newTownTrayTiles: TrayTile[] = [
  { category: "Town", label: "House", art: "house", cost: 50 },
  {
    category: "Town",
    label: "Warehouse",
    art: "warehouse",
    cost: 200,
    missing: "planks",
  },
  { category: "Town", label: "Granary", art: "granary", cost: 120 },
  { category: "Town", label: "Fire Watch", art: "fire-watch", cost: 60 },
  {
    category: "Town",
    label: "Library",
    art: "library",
    cost: 150,
    needs: "Scholarship",
  },
  {
    category: "Gather",
    label: "Lumberjack",
    art: "lumberjack-hut",
    cost: 80,
    makes: "wood",
  },
  { category: "Gather", label: "Forester", art: "forester", cost: 60 },
  { category: "Gather", label: "Farm", art: "farm", cost: 60, makes: "food" },
  {
    category: "Gather",
    label: "Mine",
    art: "mine",
    cost: 120,
    needs: "Mining",
  },
  {
    category: "Craft",
    label: "Sawmill",
    art: "sawmill",
    cost: 120,
    makes: "planks",
  },
  {
    category: "Craft",
    label: "Bakery",
    art: "bakery",
    cost: 90,
    makes: "bread",
  },
  {
    category: "Craft",
    label: "Quern House",
    art: "quern-house",
    cost: 60,
    makes: "flour",
  },
  {
    category: "Craft",
    label: "Windmill",
    art: "windmill",
    cost: 110,
    needs: "Milling",
  },
  {
    category: "Craft",
    label: "Weaver",
    art: "weaver",
    cost: 120,
    needs: "Weaving",
  },
];
