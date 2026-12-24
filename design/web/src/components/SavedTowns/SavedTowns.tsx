import type { CSSProperties } from "react";
import { BuildingSprite, type BuildingArt } from "../BuildingSprite/BuildingSprite";
import { InsetList, ListRow } from "../InsetList/InsetList";
import { Sheet } from "../Sheet/Sheet";
import "./SavedTowns.css";

export interface SavedTown {
  /** The town's name, or its scenario's or chapter's title. While nothing is known: the save's date. */
  title: string;
  /** A campaign or scenario town: listed in the second section. */
  campaign?: boolean;
  /** "The Long Chronicle · Chapter 3" or "Scenario". */
  subtitle?: string;
  /** A finished campaign or scenario town. */
  result?: "won" | "lost";
  /** "Medieval · 1206 · 184 residents", or "1208 · 96 residents · 2 of 4 goals" for a chapter. */
  detail?: string;
  /** "Played 2 hours ago". */
  played?: string;
  /** Drawn by age: `vineyard`, `house`, `guild-hall`, `smelter`, `monument`. */
  picture?: BuildingArt;
  /** The save is still loading: a spinner stands where the picture goes. */
  loading?: boolean;
  /** The save can't be loaded: the row is disabled and says so. */
  unreadable?: boolean;
  /** A newer version of the game saved it: the row is disabled and says so. */
  needsUpdate?: boolean;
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

const sections = [
  { header: "Free play", campaign: false },
  { header: "Campaigns and scenarios", campaign: true },
];

function Row({ town, onOpen }: { town: SavedTown; onOpen?: (town: SavedTown) => void }) {
  const warning = town.needsUpdate ? "Update the game to open this town" : town.unreadable ? "This town can't be opened" : null;
  return (
    <ListRow onClick={warning ? undefined : () => onOpen?.(town)}>
      <div className={warning ? "cb-saved-town cb-saved-town--closed" : "cb-saved-town"}>
        <div className="cb-saved-town__picture" aria-hidden="true">
          {town.loading ? <span className="cb-saved-town__spinner" /> : null}
          {town.picture && !town.loading ? <BuildingSprite building={town.picture} /> : null}
        </div>
        <div>
          <div className="cb-saved-town__title">
            {town.title}
            {town.result ? (
              <span className={`cb-saved-town__result cb-saved-town__result--${town.result}`}>
                {town.result === "won" ? "✓ Won" : "Lost"}
              </span>
            ) : null}
          </div>
          {town.subtitle ? <div className="cb-saved-town__accent">{town.subtitle}</div> : null}
          {town.detail ? <div className="cb-saved-town__line">{town.detail}</div> : null}
          {warning ? (
            <div className="cb-saved-town__accent">▲ {warning}</div>
          ) : town.played ? (
            <div className="cb-saved-town__line">{town.played}</div>
          ) : null}
        </div>
      </div>
    </ListRow>
  );
}

/** The "Your Towns" sheet: free play, then campaigns and scenarios; a tap opens the town. */
export function SavedTowns({ towns, width, height, style, onClose, onOpen }: SavedTownsProps) {
  return (
    <Sheet title="Your Towns" doneLabel="Close" onDone={onClose} width={width} height={height} style={style}>
      {sections.map(({ header, campaign }) => {
        const rows = towns.filter((town) => Boolean(town.campaign) === campaign);
        return rows.length ? (
          <InsetList key={header} header={header}>
            {rows.map((town, index) => (
              <Row key={index} town={town} onOpen={onOpen} />
            ))}
          </InsetList>
        ) : null;
      })}
    </Sheet>
  );
}
