import type { CSSProperties } from "react";
import { BuildingSprite, type BuildingArt } from "../BuildingSprite/BuildingSprite";
import { InsetList, ListRow } from "../InsetList/InsetList";
import { Sheet } from "../Sheet/Sheet";
import "./SavedTowns.css";

export interface SavedTown {
  /** "Medieval · 1206" or a chapter's title. While loading or unreadable: the save's date. */
  title: string;
  /** "184 residents", or "1208 · 96 residents" for a chapter. */
  detail?: string;
  /** "Played 2 hours ago". */
  played?: string;
  /** Drawn by age: `vineyard`, `house`, `guild-hall`, `smelter`, `monument`. */
  picture?: BuildingArt;
  /** The save is still loading: a spinner stands where the picture goes. */
  loading?: boolean;
  /** The save can't be loaded: the row is disabled and says so. */
  unreadable?: boolean;
}

export interface SavedTownsProps {
  /** Every saved town, newest first. */
  towns: SavedTown[];
  /** Sheet width in px. Default 100% of the parent. */
  width?: number;
  /** Sheet height in px; the list scrolls past it. Default auto. */
  height?: number;
  style?: CSSProperties;
  onClose?: () => void;
  /** A readable row was tapped. */
  onOpen?: (town: SavedTown) => void;
}

/** The "Your Towns" sheet: one row per save; a tap opens the town. */
export function SavedTowns({ towns, width, height, style, onClose, onOpen }: SavedTownsProps) {
  return (
    <Sheet title="Your Towns" doneLabel="Close" onDone={onClose} width={width} height={height} style={style}>
      <InsetList>
        {towns.map((town, index) => (
          <ListRow key={index} onClick={town.unreadable ? undefined : () => onOpen?.(town)}>
            <div className={town.unreadable ? "cb-saved-town cb-saved-town--unreadable" : "cb-saved-town"}>
              <div className="cb-saved-town__picture" aria-hidden="true">
                {town.loading ? <span className="cb-saved-town__spinner" /> : null}
                {town.picture && !town.loading && !town.unreadable ? <BuildingSprite building={town.picture} /> : null}
              </div>
              <div>
                <div className="cb-saved-town__title">{town.title}</div>
                {town.detail ? <div className="cb-saved-town__line">{town.detail}</div> : null}
                {town.unreadable ? (
                  <div className="cb-saved-town__warning">▲ This town can't be opened</div>
                ) : town.played ? (
                  <div className="cb-saved-town__line">{town.played}</div>
                ) : null}
              </div>
            </div>
          </ListRow>
        ))}
      </InsetList>
    </Sheet>
  );
}
