import type { ReactNode } from "react";
import { BuildingSprite, type BuildingArt } from "../BuildingSprite/BuildingSprite";
import { Glass } from "../Glass/Glass";
import { GoodIcon, goodName, type Good } from "../GoodIcon/GoodIcon";
import type { StockLine } from "../StocksTray/StocksTray";
import "./StocksPanel.css";

/** What came in and who used one good, shown in place of the list. */
export interface StockPage {
  good: Good;
  count: number;
  short?: boolean;
  /** "This season", and "Last season" once one has ended. */
  columns: string[];
  /** Groups of rows, a figure for each column. Empty -> "Nothing came in or went out this season or last". */
  sections: { title?: string; rows: { label: string; figures: number[] }[] }[];
  /** "1 building site waits for 4 planks", with the oldest waiting site's picture. */
  waiting?: { text: string; building: BuildingArt };
  /** The player has more than one island: the figures count them all. */
  allIslands?: boolean;
}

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
  /** The open good's page; without it the panel lists the goods. */
  page?: StockPage;
  onGood?: (good: Good) => void;
  onBack?: () => void;
  onToggleAll?: () => void;
  onClose?: () => void;
}

/** The iPhone's stocks panel: the goods that matter in three columns, above the thumb bar. */
export function StocksPanel({ island, stocks, all = false, page, onGood, onBack, onToggleAll, onClose }: StocksPanelProps) {
  if (stocks.length === 0) return null;
  const close = (
    <button type="button" className="cb-stocks-panel__close" aria-label="Close" onClick={onClose}>
      ✕
    </button>
  );
  const listed = all ? stocks : stocks.filter((stock) => stock.count > 0 || stock.short);
  return (
    <Glass radius={12} padding="4px 12px 10px" className="cb-stocks-panel" aria-label="Island stocks">
      {page ? (
        <StockPageView page={page} close={close} onBack={onBack} />
      ) : (
        <>
          <div className="cb-stocks-panel__head">
            <h3 className="cb-stocks-panel__title">Stocks {island}</h3>
            <button type="button" className="cb-stocks-panel__all" onClick={onToggleAll}>
              {all ? "Only what matters" : `All goods (${stocks.length})`}
            </button>
            {close}
          </div>
          <div className="cb-stocks-panel__grid">
            {listed.map((stock) => (
              <button key={stock.good} type="button" className="cb-stocks-panel__good" onClick={() => onGood?.(stock.good)}>
                <GoodIcon good={stock.good} size={24} />
                <div className="cb-stocks-panel__text">
                  <small>{goodName(stock.good)}</small>
                  <strong className={stock.short ? "cb-stocks-panel__low" : undefined}>
                    {stock.count}
                    {stock.short ? <span className="cb-stocks-panel__short">short</span> : null}
                  </strong>
                </div>
              </button>
            ))}
          </div>
        </>
      )}
    </Glass>
  );
}

function StockPageView({ page, close, onBack }: { page: StockPage; close: ReactNode; onBack?: () => void }) {
  return (
    <>
      <div className="cb-stocks-panel__head">
        <button type="button" className="cb-stocks-panel__back" aria-label="Back to all stocks" onClick={onBack}>
          <span aria-hidden="true">‹</span>
          <GoodIcon good={page.good} size={24} />
          {goodName(page.good)} {page.count}
        </button>
        {page.short ? <span className="cb-stocks-panel__short">short</span> : null}
        <span className="cb-stocks-panel__space" />
        {close}
      </div>
      <div className="cb-stocks-panel__page">
        {page.sections.length === 0 ? (
          <p className="cb-stocks-panel__note">Nothing came in or went out this season or last</p>
        ) : (
          <table className="cb-stocks-panel__table">
            <thead>
              <tr>
                <th />
                {page.columns.map((column) => (
                  <th key={column}>{column}</th>
                ))}
              </tr>
            </thead>
            {page.sections.map((section, index) => (
              <tbody key={section.title ?? index}>
                {section.title ? (
                  <tr className="cb-stocks-panel__group">
                    <th colSpan={page.columns.length + 1}>{section.title}</th>
                  </tr>
                ) : null}
                {section.rows.map((row) => (
                  <tr key={row.label}>
                    <th scope="row">{row.label}</th>
                    {row.figures.map((figure, column) => (
                      <td key={page.columns[column]}>{figure}</td>
                    ))}
                  </tr>
                ))}
              </tbody>
            ))}
          </table>
        )}
        {page.allIslands && page.sections.length > 0 ? <p className="cb-stocks-panel__note">On all your islands</p> : null}
        {page.waiting ? (
          <div className="cb-stocks-panel__waiting">
            <BuildingSprite building={page.waiting.building} style={{ width: 22, height: 22, objectFit: "contain" }} />
            <span>{page.waiting.text}</span>
          </div>
        ) : null}
      </div>
    </>
  );
}
