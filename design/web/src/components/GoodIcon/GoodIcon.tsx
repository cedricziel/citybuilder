import type { CSSProperties } from "react";
import { goodSprites, type goodSpritesKey } from "../../generated/goods";

/** A tradeable good, named as in the game's `Good` enum (kebab-case). */
export type Good = goodSpritesKey;

// A record over `Good`, so the compiler rejects a list that misses a good or names one too many.
const inCatalogOrder: Record<Good, true> = {
  wood: true,
  planks: true,
  food: true,
  bread: true,
  grain: true,
  flour: true,
  ore: true,
  charcoal: true,
  iron: true,
  tools: true,
  wool: true,
  cloth: true,
  hops: true,
  beer: true,
  grapes: true,
  wine: true,
  "tea-leaves": true,
  tea: true,
  "coffee-cherries": true,
  coffee: true,
  herbs: true,
};

/** Every good, in the app's `Good.allCases` order. */
export const goods = Object.keys(inCatalogOrder) as Good[];

/** "Coffee cherries" from `coffee-cherries`. */
export function goodName(good: Good): string {
  const words = good.replace(/-/g, " ");
  return words.charAt(0).toUpperCase() + words.slice(1);
}

export interface GoodIconProps {
  good: Good;
  /** Rendered size in px. The icon is drawn on a 24 px grid; the HUD draws it at 16, cost chips at 14. */
  size?: number;
  style?: CSSProperties;
}

/**
 * The game's icon for a good: the object itself in natural colours inside a
 * dark warm outline, hand-authored as SVG (`scripts/art/goods_icons.py`), so
 * it stays sharp at any size.
 */
export function GoodIcon({ good, size = 16, style }: GoodIconProps) {
  return (
    <img
      src={goodSprites[good]}
      alt={goodName(good)}
      width={size}
      height={size}
      style={{ display: "inline-block", flex: "none", ...style }}
    />
  );
}
