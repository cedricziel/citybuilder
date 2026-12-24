import { Glass } from "../Glass/Glass";
import { GoodIcon, goodName } from "../GoodIcon/GoodIcon";
import type { StockLine } from "../StocksTray/StocksTray";
import "./StocksPanel.css";

export interface StocksPanelProps {
  /** The island's name, for the title: "Stocks Greenhold". */
  island: string;
  /**
   * Every good the island holds or can store, in catalog order. A good with a count of 0 that
   * someone on the island needs has `short`. Empty -> renders nothing.
   */
  stocks: StockLine[];
  /** List every good; else only those held or short. Default false. */
  all?: boolean;
  onToggleAll?: () => void;
  onClose?: () => void;
}

/** The iPhone's stocks panel: the goods that matter in three columns, above the thumb bar. */
export function StocksPanel({ island, stocks, all = false, onToggleAll, onClose }: StocksPanelProps) {
  if (stocks.length === 0) return null;
  const listed = all ? stocks : stocks.filter((stock) => stock.count > 0 || stock.short);
  return (
    <Glass radius={12} padding="4px 12px 10px" className="cb-stocks-panel" aria-label="Island stocks">
      <div className="cb-stocks-panel__head">
        <h3 className="cb-stocks-panel__title">Stocks {island}</h3>
        <button type="button" className="cb-stocks-panel__all" onClick={onToggleAll}>
          {all ? "Only what matters" : `All goods (${stocks.length})`}
        </button>
        <button type="button" className="cb-stocks-panel__close" aria-label="Close" onClick={onClose}>
          ✕
        </button>
      </div>
      <div className="cb-stocks-panel__grid">
        {listed.map((stock) => (
          <div key={stock.good} className="cb-stocks-panel__good">
            <GoodIcon good={stock.good} size={24} />
            <div className="cb-stocks-panel__text">
              <small>{goodName(stock.good)}</small>
              <strong className={stock.short ? "cb-stocks-panel__low" : undefined}>
                {stock.count}
                {stock.short ? <span className="cb-stocks-panel__short">short</span> : null}
              </strong>
            </div>
          </div>
        ))}
      </div>
    </Glass>
  );
}
