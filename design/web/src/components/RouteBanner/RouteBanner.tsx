import { Parchment } from "../Parchment/Parchment";
import { PortButton } from "../Inspector/PortButton";
import "./RouteBanner.css";

export interface RouteBannerProps {
  /** "Hops are on their way", or "Nothing sails yet". */
  title: string;
  /** What sails where and when the first load lands, or what stands in the way. */
  text: string;
  /** Nothing sails: the banner has no buttons. */
  failed?: boolean;
  onFollow?: () => void;
  onUndo?: () => void;
}

/**
 * The parchment banner after a good was told to sail home, above the bottom
 * controls. It closes on either button or after 20 seconds of play.
 */
export function RouteBanner({ title, text, failed, onFollow, onUndo }: RouteBannerProps) {
  return (
    <Parchment radius={10} padding="12px" className="cb-route-banner">
      <div role="status">
        <div className="cb-parchment-title cb-route-banner__title">{title}</div>
        <div className="cb-route-banner__text">{text}</div>
      </div>
      {failed ? null : (
        <div className="cb-route-banner__actions">
          <PortButton primary onClick={onFollow}>
            Follow ship
          </PortButton>
          <PortButton onClick={onUndo}>Undo</PortButton>
        </div>
      )}
    </Parchment>
  );
}
