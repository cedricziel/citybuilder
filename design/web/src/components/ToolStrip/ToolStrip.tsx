import { useLayoutEffect, useRef, useState } from "react";
import { buildingSprites } from "../../generated/buildings";
import type { BuildingArt } from "../BuildingSprite/BuildingSprite";
import type { CostLine } from "../CostBreakdown/CostBreakdown";
import { Glass } from "../Glass/Glass";
import { GoodChip } from "../GoodChip/GoodChip";
import { Icon } from "../Icon/Icon";
import "./ToolStrip.css";
import { retina } from "../retina";

export interface ToolStripProps {
  /** The armed tool's name: "House", "Lumberjack", "Demolish". */
  tool: string;
  /** The armed building's sprite; omit for Demolish (a red cross). */
  art?: BuildingArt;
  /** Price in dollars; omitted or 0 shows none. */
  cost?: number;
  /**
   * The hint: "Click or drag to place house" on the Mac, "Tap to position, then tap ✓ to place" for a
   * building on touch ("Tap or drag to place road" for a road), with " · 18 trees in reach" for a
   * lumberjack and the first-hour guide's warning (" · No farm yet: residents need food").
   */
  hint: string;
  /** The road warning, on a line of its own under the hint. */
  roadLine?: string;
  /** Both road lines while the armed building needs a road: the strip is as wide as the longest. */
  roadReserve?: string[];
  /** The materials the building takes, as have/need chips: beside the name, or on a row of their own. */
  materials?: CostLine[];
  onCancel?: () => void;
}

/** A chip with a six-digit stock, as wide as CityUI reserves for it. */
const reservedChip = 74;
/** The least the name's column gets beside the chips (`ToolStripArrangement` in CityUI). */
const minimumText = 140;

/**
 * The armed tool along the bottom of the screen: its sprite, name and
 * price, what to do, the materials it takes and a cancel cross, on a 12pt
 * glass strip. Where the materials do not fit beside the name, they take a
 * row of their own under it. The rejection banner sits right above it. On
 * iPhone the `PlacementBar` takes its place while a building waits for
 * confirmation.
 */
export function ToolStrip({ tool, art, cost, hint, roadLine, roadReserve = [], materials = [], onCancel }: ToolStripProps) {
  const start = useRef<HTMLSpanElement>(null);
  const [stacked, setStacked] = useState(false);
  useLayoutEffect(() => {
    const strip = start.current?.parentElement;
    const room = strip?.parentElement?.clientWidth;
    const title = strip?.querySelector<HTMLElement>(".cb-tool-strip__title");
    if (!room || !title || materials.length === 0) return setStacked(false);
    // Padding 16, art 32, cancel 36, divider 1 and four gaps of 10.
    const beside = room - 16 - 32 - 36 - 1 - 40 - materials.length * reservedChip - (materials.length - 1) * 10;
    setStacked(beside < Math.max(title.scrollWidth, minimumText));
  });
  const chips = materials.map((line) => (
    <GoodChip
      key={line.good}
      good={line.good}
      have={line.have}
      need={line.need}
      status={line.status ?? (line.have >= line.need ? "ok" : "blocked")}
    />
  ));
  return (
    <Glass radius={12} padding="6px 6px 6px 10px" className={`cb-tool-strip ${stacked ? "cb-tool-strip--stacked" : ""}`}>
      <span className="cb-tool-strip__art" ref={start}>
        {art ? <img {...retina(buildingSprites[art])} alt="" /> : <Icon name="xmark" size={16} color="var(--cb-red)" />}
      </span>
      <span className="cb-tool-strip__text">
        <span className="cb-tool-strip__title">
          {tool}
          {cost ? <span className="cb-tool-strip__cost"> · ${cost.toLocaleString("en-US")}</span> : null}
        </span>
        <span className="cb-tool-strip__hint">{hint}</span>
        {roadReserve.map((line) => (
          <span key={line} className="cb-tool-strip__reserve" aria-hidden="true">
            {line}
          </span>
        ))}
        {roadLine ? <span className="cb-tool-strip__road">{roadLine}</span> : null}
      </span>
      {chips.length > 0 && !stacked ? (
        <>
          <span className="cb-tool-strip__divider" />
          {chips}
        </>
      ) : null}
      <button type="button" className="cb-tool-strip__cancel" aria-label="Cancel tool" onClick={onCancel}>
        <Icon name="xmark" size={13} />
      </button>
      {stacked ? <span className="cb-tool-strip__materials">{chips}</span> : null}
    </Glass>
  );
}
