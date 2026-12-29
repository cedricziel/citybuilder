import { BuildingSprite, type BuildingArt } from "../BuildingSprite/BuildingSprite";
import { Icon } from "../Icon/Icon";
import { PortButton } from "../Inspector/PortButton";
import { Parchment } from "../Parchment/Parchment";
import { ShipSprite } from "../ShipSprite/ShipSprite";
import "../RouteBanner/RouteBanner.css";
import "./SailingNote.css";

export interface SailingNoteProps {
  /**
   * "question": the first citizens ask for the luxury. "thanks": the first beer a ship brought. "idle": the ship never
   * sailed. "needsShip": the route the planner just committed has no ship. "lostLuxury": the first family that moved back down
   * for want of it. "winter": the first day of an autumn whose food won't last the winter. "idleBuilding": a building that
   * has stood a season without a road. "hunger": people are leaving a house for lack of food, once a shortage.
   * "lostGood": merchants moved back down for want of a good, told again no sooner than ten minutes later.
   * "landed": the settlers reached their island. "yours": its town center stands, told at once to a player who watched,
   * else when they look at the island.
   */
  kind: "question" | "thanks" | "idle" | "needsShip" | "lostLuxury" | "lostGood" | "winter" | "idleBuilding" | "hunger" | "landed" | "yours";
  /** The idle building, for "idleBuilding". */
  art?: BuildingArt;
  title: string;
  text: string;
  /**
   * "Show me Kelpwall", "Go to the house", "Ships & islands", "Go to the market", "Build a farm", "Build a bakery",
   * "Show me", "Watch" or "Build a port". "lostGood" has none while its building can't be built.
   */
  action?: string;
  onAccept?: () => void;
  /** The second button of "question", "landed" and "yours", and the cross of "lostLuxury", "lostGood", "winter", "idleBuilding" and "hunger". */
  onDismiss?: () => void;
  /** The second button's words. Default "Later" for "yours", else "Not now". */
  dismissLabel?: string;
}

/**
 * The parchment note card of an island game's first voyage, of the winter ahead,
 * of an idle building and of hunger, above the bottom controls like `RouteBanner`. It takes
 * no focus, does not pause, and closes by itself after 20 seconds of play.
 * "lostLuxury", "lostGood", "winter", "idleBuilding" and "hunger" also have a cross; "question", "landed" and "yours" a second button.
 */
export function SailingNote({ kind, art = "farm", title, text, action, onAccept, onDismiss, dismissLabel }: SailingNoteProps) {
  const hasSecond = kind === "question" || kind === "landed" || kind === "yours";
  const hasCross = kind === "lostLuxury" || kind === "lostGood" || kind === "winter" || kind === "idleBuilding" || kind === "hunger";
  return (
    <Parchment radius={10} padding="12px" className="cb-route-banner">
      <div role="status" className={hasCross ? "cb-sailing-note--closable" : undefined}>
        <div className="cb-sailing-note__head">
          {kind === "idle" || kind === "needsShip" ? (
            <Icon name="ferry.fill" size={24} />
          ) : kind === "landed" ? (
            <ShipSprite heading="e" sailing={false} scale={0.5} />
          ) : kind === "yours" ? (
            <BuildingSprite building="town-center" scale={0.33} />
          ) : (
            <BuildingSprite building={kind === "winter" ? "farm" : kind === "idleBuilding" ? art : "house"} scale={0.5} />
          )}
          <span className="cb-parchment-title cb-route-banner__title">{title}</span>
        </div>
        <div className="cb-route-banner__text">{text}</div>
        {hasCross ? (
          <button type="button" className="cb-sailing-note__close" aria-label="Close" onClick={onDismiss}>
            <Icon name="xmark" size={14} />
          </button>
        ) : null}
      </div>
      {action || hasSecond ? (
        <div className="cb-route-banner__actions">
          {action ? (
            <PortButton primary={hasSecond || hasCross} onClick={onAccept}>
              {action}
            </PortButton>
          ) : null}
          {hasSecond ? <PortButton onClick={onDismiss}>{dismissLabel ?? (kind === "yours" ? "Later" : "Not now")}</PortButton> : null}
        </div>
      ) : null}
    </Parchment>
  );
}
