import { Glass } from "../Glass/Glass";
import { GoodChip } from "../GoodChip/GoodChip";
import { goodName, type Good } from "../GoodIcon/GoodIcon";
import "./StocksTray.css";

export interface StockLine {
  good: Good;
  count: number;
  /** None left of a good someone on the island needs: the phone's panel marks it. */
  short?: boolean;
}

export interface StocksTrayProps {
  /** The island's name, for the caption: "GREENHOLD STOCKS · 6 GOODS". Without one it reads "ISLAND STOCKS". */
  island?: string;
  /** Every good the island holds, in catalog order. Empty -> renders nothing. */
  stocks: StockLine[];
  /**
   * Columns of 96pt chips. The game picks as many as fit the width beside
   * the right column, up to 6, and never more than there are goods.
   * Default 3. The iPhone shows StocksPanel instead.
   */
  columns?: number;
}

/** As many 96pt columns as fit `width`, up to 6 (`StocksTrayLayout.columns` in CityUI). */
export function stocksTrayColumns(width: number): number {
  return Math.min(6, Math.floor((width - 28 + 14) / 110));
}

/** The current island's stocks, dropped down from the status pill's island button. */
export function StocksTray({ island, stocks, columns = 3 }: StocksTrayProps) {
  if (stocks.length === 0) return null;
  const count = Math.max(1, Math.min(columns, stocks.length));
  return (
    <Glass radius={12} padding="10px 14px" className="cb-stocks" aria-label="Island stocks">
      <div className="cb-stocks__caption">
        {island || "Island"} stocks · {stocks.length} goods
      </div>
      <div className="cb-stocks__grid" style={{ gridTemplateColumns: `repeat(${count}, 96px)` }}>
        {stocks.map((stock) => (
          <span key={stock.good} className="cb-stocks__item">
            <GoodChip good={stock.good} count={stock.count} />
            <span className="cb-stocks__name">{goodName(stock.good)}</span>
          </span>
        ))}
      </div>
    </Glass>
  );
}
