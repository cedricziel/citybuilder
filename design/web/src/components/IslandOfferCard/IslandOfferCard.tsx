import { GoodIcon } from "../GoodIcon/GoodIcon";
import { Icon } from "../Icon/Icon";
import { PortButton } from "../Inspector/PortButton";
import { Parchment } from "../Parchment/Parchment";
import "./IslandOfferCard.css";

export interface IslandOfferCardProps {
  /** The island's name, "Settlers sail to Kelpwall" or "Your settlers are back". */
  title: string;
  /** "Nobody lives here yet", on an island's card. */
  caption?: string;
  /** What the island is good for: on the offer, and on one no ship can reach. */
  forest?: { title: string; why: string };
  /** What the card says instead of a price: no ship can get there, another island first, the voyage, the return. */
  text?: string;
  /** What the price pays for and what stays in the till, each with its amount. */
  rows?: [string, string][];
  /** Short of money: how full the till is (0 to 1), what is missing and what the price is. */
  missing?: { fill: number; label: string; reserve: string };
  /** "Until they land you can call them back. You get everything back." */
  promise?: string;
  /** "Send settlers · $10,000", "Follow ship" or "Good". */
  action?: string;
  /** "Call back", beside "Follow ship". */
  secondAction?: string;
  /** False on the settlers' return, which "Good" closes. Default true. */
  closable?: boolean;
  /** "Close", read out for the cross. */
  closeLabel?: string;
  onAccept?: () => void;
  onSecond?: () => void;
  onClose?: () => void;
}

/**
 * The inspector card of an island nobody has settled: the offer with its price and what the
 * till still lacks, the voyage there with "Call back", and the settlers' return.
 */
export function IslandOfferCard({
  title,
  caption,
  forest,
  text,
  rows,
  missing,
  promise,
  action,
  secondAction,
  closable = true,
  closeLabel = "Close",
  onAccept,
  onSecond,
  onClose,
}: IslandOfferCardProps) {
  return (
    <Parchment radius={10} padding="12px" className="cb-island-offer">
      <div className="cb-island-offer__head">
        <div className="cb-island-offer__titles">
          <span className="cb-parchment-title cb-island-offer__title">{title}</span>
          {caption ? <span className="cb-island-offer__caption">{caption}</span> : null}
        </div>
        {closable ? (
          <button type="button" className="cb-island-offer__close" aria-label={closeLabel} onClick={onClose}>
            <span>
              <Icon name="xmark" size={14} />
            </span>
          </button>
        ) : null}
      </div>
      {forest ? (
        <div className="cb-island-offer__forest">
          <GoodIcon good="wood" size={30} />
          <div>
            <b>{forest.title}</b>
            <span>{forest.why}</span>
          </div>
        </div>
      ) : null}
      {text ? <div>{text}</div> : null}
      {rows?.map(([label, amount]) => (
        <div key={label} className="cb-island-offer__row">
          <span>{label}</span>
          <b className="cb-mono">{amount}</b>
        </div>
      ))}
      {missing ? (
        <div className="cb-island-offer__missing">
          <div className="cb-island-offer__meter" aria-hidden="true">
            <i style={{ width: `${Math.round(missing.fill * 100)}%` }} />
          </div>
          <b>{missing.label}</b>
          <small>{missing.reserve}</small>
        </div>
      ) : null}
      {action ? (
        <div className="cb-island-offer__actions">
          <PortButton primary onClick={onAccept}>
            {action}
          </PortButton>
          {secondAction ? <PortButton onClick={onSecond}>{secondAction}</PortButton> : null}
        </div>
      ) : null}
      {promise ? <small>{promise}</small> : null}
    </Parchment>
  );
}
