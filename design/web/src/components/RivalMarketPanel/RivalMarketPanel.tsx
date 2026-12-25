import { Glass } from "../Glass/Glass";
import { GoodIcon, goodName, type Good } from "../GoodIcon/GoodIcon";
import "./RivalMarketPanel.css";

export interface RivalOffer {
  good: Good;
  /** "12 available" or "wants 20". */
  amount: string;
  /** "$5". */
  price: string;
}

export interface RivalMarketPanelProps {
  /** What the rival sells; empty reads "Nothing for sale". */
  sells: RivalOffer[];
  /** What the rival buys; empty reads "Buying nothing". */
  buys: RivalOffer[];
  /** On its own glass card; in the inspector it sits under the port's Details. Default true. */
  framed?: boolean;
}

function Offers({ offers, empty }: { offers: RivalOffer[]; empty: string }) {
  if (offers.length === 0) return <div className="cb-rival-market__empty">{empty}</div>;
  return (
    <>
      {offers.map((offer) => (
        <div key={offer.good} className="cb-rival-market__row">
          <GoodIcon good={offer.good} size={18} />
          <div className="cb-rival-market__name">
            <b>{goodName(offer.good)}</b>
            <span>{offer.amount}</span>
          </div>
          <span>{offer.price}</span>
        </div>
      ))}
    </>
  );
}

/** The Market section of a rival port's inspector: a row per good the rival sells or buys, without buttons. */
export function RivalMarketPanel({ sells, buys, framed = true }: RivalMarketPanelProps) {
  const body = (
    <div className="cb-rival-market">
      <div className="cb-rival-market__header">Market</div>
      <div className="cb-rival-market__sub">Sells</div>
      <Offers offers={sells} empty="Nothing for sale" />
      <div className="cb-rival-market__sub">Buys</div>
      <Offers offers={buys} empty="Buying nothing" />
    </div>
  );
  return framed ? (
    <Glass radius={10} padding={12} style={{ display: "inline-block" }}>
      {body}
    </Glass>
  ) : (
    body
  );
}
