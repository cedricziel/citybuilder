import { GoodIcon, goodName, type Good } from "../GoodIcon/GoodIcon";
import { Icon } from "../Icon/Icon";
import { Parchment } from "../Parchment/Parchment";
import { SessionBanner } from "../SessionBanner/SessionBanner";
import "./MarketSheet.css";

export type MarketAmount = 1 | 5 | "max";

export interface RegularDelivery {
  on: boolean;
  /** "Up to 3 each season, $32 each", or what came: "2 of 7 came: treasury stays above $500". */
  detail: string;
  /** After the game is over. */
  disabled?: boolean;
}

/** A Buy or Sell button: what it moves and costs, or why it moves nothing. */
export type MarketTrade =
  { amount: number; money: string } | { reason: string };

export interface MarketSheetRow {
  good: Good;
  /** The units on the island. */
  stock: number;
  /** One unit's price to buy, "$32"; omit when the market never sells the good. */
  buy?: string;
  /** One unit's price to sell; omit when the market never buys it. */
  sell?: string;
  /** The row is open: the amounts, Buy, Sell and what is left this season. */
  open?: {
    amount: MarketAmount;
    buy: MarketTrade;
    sell: MarketTrade;
    /** Under the luxury, once there are merchants: "3 each season. Your merchants drink up to 8." */
    thirst?: string;
    /** "This season: 3 left to buy, 20 to sell". */
    left: string;
    /** The home town center's regular delivery, under the luxury. */
    delivery?: RegularDelivery;
  };
}

/** The sheet's own words; English unless a preview shows another language. */
export const marketWords = {
  title: "Market",
  done: "Done",
  columnBuy: "Buy",
  columnSell: "Sell",
  have: (count: number) => (count > 0 ? `You have ${count}` : "You have none"),
  buy: (count: number) => `Buy ${count}`,
  sell: (count: number) => `Sell ${count}`,
  amount: "Amount",
  delivery: "Regular delivery",
  others: (count: number) => `Other goods (${count})`,
  name: goodName,
};

export interface MarketSheetProps {
  /**
   * `sheet` fills the foot of an iPhone. `panel` is the 350px panel that takes the town center
   * card's place on iPad and Mac, no taller than its rows. `tv` is Apple TV's 820px panel at the
   * right edge, over a dimmed map.
   */
  variant?: "sheet" | "panel" | "tv";
  /** The button under the remote's focus, on Apple TV. */
  focused?: "buy" | "sell";
  /** The player's money, "$999,259". */
  money: string;
  /** "Your citizens want beer", while they do. */
  wish?: string;
  rows: MarketSheetRow[];
  /** The goods under "Other goods (n)". */
  others?: number;
  /** An urgent message at the bottom of the sheet: "Fire!". */
  banner?: { title: string; description: string };
  /** Height in px; the rows scroll past it. */
  height?: number;
  /** Replaces the English words, for another language. */
  words?: Partial<typeof marketWords>;
  onDone?: () => void;
  onToggle?: (good: Good) => void;
  onAmount?: (good: Good, amount: MarketAmount) => void;
  onTrade?: (good: Good, direction: "buy" | "sell") => void;
  onDelivery?: (good: Good) => void;
}

/**
 * The town center's market, a parchment sheet on iPhone and a panel on iPad, Mac and Apple TV, with
 * its title, the money and Done always on top while the rows scroll. A row opens to the amounts 1, 5
 * and Max., one Buy and one Sell.
 */
export function MarketSheet({
  variant = "sheet",
  focused,
  money,
  wish,
  rows,
  others = 0,
  banner,
  height,
  words,
  onDone,
  onToggle,
  onAmount,
  onTrade,
  onDelivery,
}: MarketSheetProps) {
  const say = { ...marketWords, ...words };
  return (
    <Parchment
      radius={variant === "sheet" ? 14 : 10}
      className={[
        "cb-market-sheet",
        variant === "sheet" ? "" : `cb-market-sheet--${variant}`,
        focused ? `cb-market-sheet--focus-${focused}` : "",
      ]
        .filter(Boolean)
        .join(" ")}
      style={{ height }}
    >
      <div className="cb-market-sheet__bar">
        <span className="cb-parchment-title cb-market-sheet__title">{say.title}</span>
        <span className="cb-market-sheet__money">{money}</span>
        <button
          type="button"
          className="cb-market-sheet__done"
          onClick={onDone}
        >
          {say.done}
        </button>
      </div>
      <div className="cb-market-sheet__list">
        {wish ? <div className="cb-market-sheet__wish">{wish}</div> : null}
        <div className="cb-market-sheet__columns" aria-hidden="true">
          <b>{say.columnBuy}</b>
          <b>{say.columnSell}</b>
          <i />
        </div>
        {rows.map((row) =>
          row.open ? (
            <div key={row.good} className="cb-market-sheet__open">
              <Summary row={row} say={say} onToggle={onToggle} />
              <Strip
                say={say}
                good={row.good}
                open={row.open}
                onAmount={onAmount}
                onTrade={onTrade}
              />
              {row.open.delivery ? (
                <button
                  type="button"
                  role="switch"
                  aria-checked={row.open.delivery.on}
                  className="cb-market-sheet__delivery"
                  onClick={() => onDelivery?.(row.good)}
                >
                  <span>
                    <b>{say.delivery}</b>
                    <small>{row.open.delivery.detail}</small>
                  </span>
                  <i />
                </button>
              ) : null}
            </div>
          ) : (
            <Summary key={row.good} row={row} say={say} onToggle={onToggle} />
          ),
        )}
        {others > 0 ? (
          <button
            type="button"
            className="cb-market-sheet__row"
            aria-expanded={false}
          >
            <span>
              <strong>{say.others(others)}</strong>
            </span>
            <Icon name="chevron.down" size={14} />
          </button>
        ) : null}
      </div>
      {banner ? (
        <div className="cb-market-sheet__banner">
          <SessionBanner
            title={banner.title}
            description={banner.description}
          />
        </div>
      ) : null}
    </Parchment>
  );
}

function Summary({
  row,
  say,
  onToggle,
}: {
  row: MarketSheetRow;
  say: typeof marketWords;
  onToggle?: MarketSheetProps["onToggle"];
}) {
  const price = (value?: string) => (
    <b className={value ? undefined : "cb-market-sheet__never"}>
      {value ?? "–"}
    </b>
  );
  return (
    <button
      type="button"
      className="cb-market-sheet__row"
      aria-expanded={!!row.open}
      onClick={() => onToggle?.(row.good)}
    >
      <GoodIcon good={row.good} size={30} />
      <span>
        <strong>{say.name(row.good)}</strong>
        <small>{say.have(row.stock)}</small>
      </span>
      {price(row.buy)}
      {price(row.sell)}
      <Icon name={row.open ? "chevron.up" : "chevron.down"} size={14} />
    </button>
  );
}

function Strip({
  good,
  open,
  say,
  onAmount,
  onTrade,
}: {
  good: Good;
  open: NonNullable<MarketSheetRow["open"]>;
  say: typeof marketWords;
} & Pick<
  MarketSheetProps,
  "onAmount" | "onTrade"
>) {
  const trade = (direction: "buy" | "sell", value: MarketTrade) =>
    "reason" in value ? (
      <button type="button" className="cb-market-sheet__trade" disabled>
        <b>{value.reason}</b>
      </button>
    ) : (
      <button
        type="button"
        className={`cb-market-sheet__trade cb-market-sheet__trade--${direction}`}
        onClick={() => onTrade?.(good, direction)}
      >
        <b>
          {direction === "buy" ? say.buy(value.amount) : say.sell(value.amount)}
        </b>
        <small>{value.money}</small>
      </button>
    );
  return (
    <div className="cb-market-sheet__strip">
      <div
        className="cb-market-sheet__amounts"
        role="group"
        aria-label={say.amount}
      >
        {([1, 5, "max"] as const).map((amount) => (
          <button
            type="button"
            key={amount}
            aria-pressed={amount === open.amount}
            onClick={() => onAmount?.(good, amount)}
          >
            {amount === "max" ? "Max." : amount}
          </button>
        ))}
      </div>
      <div className="cb-market-sheet__trades">
        {trade("buy", open.buy)}
        {trade("sell", open.sell)}
      </div>
      {open.thirst ? <div className="cb-market-sheet__thirst">{open.thirst}</div> : null}
      <div className="cb-market-sheet__left">{open.left}</div>
    </div>
  );
}

/** An island town whose citizens ask for beer: its row first and open. */
export const sampleSheetRows: MarketSheetRow[] = [
  {
    good: "beer",
    stock: 0,
    buy: "$32",
    sell: "$8",
    open: {
      amount: "max",
      buy: { amount: 3, money: "$96" },
      sell: { reason: "None to sell" },
      left: "This season: 3 left to buy, 20 to sell",
      delivery: { on: false, detail: "Up to 3 each season, $32 each" },
    },
  },
  { good: "wood", stock: 24, buy: "$6", sell: "$2" },
  { good: "planks", stock: 12, buy: "$12", sell: "$4" },
  { good: "food", stock: 9, buy: "$6", sell: "$2" },
  { good: "bread", stock: 4, sell: "$6" },
  { good: "tools", stock: 30, sell: "$15" },
];
