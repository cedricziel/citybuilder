import { buildingSprites } from "../../generated/buildings";
import type { BuildingArt } from "../BuildingSprite/BuildingSprite";
import type { CostLine } from "../CostBreakdown/CostBreakdown";
import { Glass } from "../Glass/Glass";
import { GoodIcon, goodName } from "../GoodIcon/GoodIcon";
import { Icon } from "../Icon/Icon";
import "./PlacementBar.css";

export interface PlacementBarProps {
  /** The building's name: "House", "Warehouse". */
  name: string;
  /** The building's sprite. */
  art: BuildingArt;
  /** Price in dollars. */
  cost: number;
  /**
   * The materials it takes. A line with less than it needs reads as "4 of 6": red on a refused
   * site, else amber, with a line on top that says what the building will wait for.
   */
  materials?: CostLine[];
  /** Why the site is refused, e.g. "Tile occupied". It sits on top of the bar and greys the check. */
  reason?: string;
  /** Still called on a refused site: the game gives the refusal again. */
  onConfirm?: () => void;
  onCancel?: () => void;
  /** A tap on the picture: the game opens the build tray to pick another building for this site. */
  onChooseBuilding?: () => void;
}

/**
 * The iPhone's placement bar, which replaces the build bar while a building
 * waits for confirmation: picture, name, price and materials, then cancel and
 * check. The picture opens the build tray and keeps the ghost. Full width along the bottom in portrait, 372px in the bottom trailing
 * corner in landscape. A refusal reason grows upwards, so the buttons stay put.
 */
export function PlacementBar({
  name,
  art,
  cost,
  materials = [],
  reason,
  onConfirm,
  onCancel,
  onChooseBuilding,
}: PlacementBarProps) {
  const single = materials.length === 1;
  const shortClass = reason ? "cb-place-bar__short" : "cb-place-bar__waited";
  const waited = reason ? [] : materials.filter((line) => line.have < line.need);
  const waits = waited.map((line) => `${line.need - line.have} ${goodName(line.good).toLowerCase()}`).join(", ");
  return (
    <Glass padding="0" style={{ borderRadius: 14 }} className="cb-place-bar">
      {reason ? (
        <div className="cb-place-bar__why" role="status" aria-label={`Can't place: ${reason}`}>
          <Icon name="exclamationmark.triangle.fill" size={13} />
          {reason}
        </div>
      ) : waits ? (
        <div className="cb-place-bar__waits" role="status">
          <Icon name="clock" size={13} />
          You can start. It waits for {waits}
        </div>
      ) : null}
      <div className="cb-place-bar__row">
        <button type="button" className="cb-place-bar__art" aria-label="Change building" onClick={onChooseBuilding}>
          <img src={buildingSprites[art]} alt="" />
          {/* The only sign that the picture opens the tray. */}
          <span className="cb-place-bar__more">
            <Icon name="chevron.up" size={11} />
          </span>
        </button>
        <span className="cb-place-bar__text">
          <span className="cb-place-bar__title">
            <b>{name}</b>
            <i>${cost.toLocaleString("en-US")}</i>
          </span>
          {materials.length > 0 ? (
            <span className="cb-place-bar__need">
              {materials.map((line) => {
                const short = line.have < line.need;
                return (
                  <span key={line.good} className={short ? shortClass : undefined}>
                    <GoodIcon good={line.good} size={18} />
                    {short ? `${line.have} of ${line.need}` : single ? `${line.need} ${goodName(line.good).toLowerCase()}` : line.need}
                  </span>
                );
              })}
            </span>
          ) : null}
        </span>
        <button type="button" className="cb-place-bar__cancel" aria-label="Cancel" onClick={onCancel}>
          <Icon name="xmark" size={18} />
        </button>
        <button
          type="button"
          className={`cb-place-bar__confirm ${reason ? "cb-place-bar__confirm--off" : ""}`}
          aria-label="Place"
          aria-description={reason ? `Can't place: ${reason}` : undefined}
          onClick={onConfirm}
        >
          <Icon name="checkmark" size={24} />
        </button>
      </div>
    </Glass>
  );
}
