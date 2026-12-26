import { MarketSheet, WorldBackdrop, sampleSheetRows, type MarketSheetRow } from "@citybuilder/ui";

const Phone = ({ children, w = 402, h = 874 }: { children: React.ReactNode; w?: number; h?: number }) => (
  <WorldBackdrop width={w} height={h} zoom={2}>
    <div style={{ position: "absolute", left: 0, right: 0, bottom: 0 }}>{children}</div>
  </WorldBackdrop>
);

const [beer, ...rest] = sampleSheetRows;
const open = beer.open!;

// The citizens ask for beer: it comes first and open.
export const BeerWished = () => (
  <Phone>
    <MarketSheet height={762} money="$999,259" wish="Your citizens want beer" rows={sampleSheetRows} others={13} />
  </Phone>
);

// With merchants in town, the luxury's row also says how much they drink.
export const MerchantsDrink = () => (
  <Phone>
    <MarketSheet
      height={762}
      money="$999,259"
      others={13}
      rows={[{ ...beer, open: { ...open, thirst: "3 each season. Your merchants drink up to 8." } }, ...rest]}
    />
  </Phone>
);

export const AfterADelivery = () => (
  <Phone>
    <MarketSheet
      height={762}
      money="$999,259"
      wish="Your citizens want beer"
      others={13}
      rows={[
        {
          ...beer,
          stock: 3,
          open: {
            ...open,
            buy: { reason: "Sold out this season" },
            sell: { amount: 3, money: "+$24" },
            left: "This season: 0 left to buy, 20 to sell",
            delivery: { on: true, detail: "3 beer came this season" },
          },
        },
        ...rest,
      ]}
    />
  </Phone>
);

const greyed = (row: MarketSheetRow, buy: string): MarketSheetRow => ({
  ...row,
  open: {
    amount: 5,
    buy: { reason: buy },
    sell: { amount: 5, money: "+$10" },
    left: "This season: 10 left to buy, 20 to sell",
  },
});

export const ReasonsAndAFire = () => (
  <Phone>
    <MarketSheet
      height={762}
      money="$5"
      rows={[greyed(rest[0], "Your stores are full"), greyed(rest[1], "Not enough money"), ...rest.slice(2)]}
      banner={{ title: "Fire!", description: "A house is burning. A fire watch nearby puts it out." }}
    />
  </Phone>
);

const german: Record<string, string> = { beer: "Bier", wood: "Holz", planks: "Bretter", food: "Nahrung", bread: "Brot", tools: "Werkzeug" };

export const SmallPhoneGerman = () => (
  <Phone w={375} h={667}>
    <MarketSheet
      height={582}
      money="$900"
      wish="Deine Bürger wollen Bier"
      others={13}
      words={{
        title: "Markt",
        done: "Fertig",
        columnBuy: "Kauf",
        columnSell: "Verkauf",
        have: (count) => (count > 0 ? `Im Lager: ${count}` : "Keine im Lager"),
        buy: (count) => `${count} kaufen`,
        sell: (count) => `${count} verkaufen`,
        amount: "Menge",
        delivery: "Regelmäßige Lieferung",
        others: (count) => `Andere Waren (${count})`,
        name: (good) => german[good] ?? good,
      }}
      rows={[
        {
          ...beer,
          open: {
            ...open,
            sell: { reason: "Nichts zu verkaufen" },
            left: "Diese Jahreszeit: noch 3 zu kaufen, 20 zu verkaufen",
            delivery: { on: false, detail: "Bis zu 3 je Jahreszeit, je $32" },
          },
        },
        ...rest,
      ]}
    />
  </Phone>
);

// iPad and Mac: the panel in the card's place, beside the map.
export const IPadPanel = () => (
  <WorldBackdrop width={700} height={780} zoom={2}>
    <div style={{ position: "absolute", left: 310, top: 20 }}>
      <MarketSheet variant="panel" money="$1,000" wish="Your citizens want beer" rows={sampleSheetRows} others={13} />
    </div>
  </WorldBackdrop>
);

export const AppleTV = () => (
  <WorldBackdrop width={1920} height={1080} zoom={3}>
    <div style={{ position: "absolute", inset: 0, background: "rgba(0, 0, 0, 0.18)" }} />
    <div style={{ position: "absolute", right: 80, top: 146 }}>
      <MarketSheet
        variant="tv"
        height={854}
        focused="buy"
        money="$1,000"
        wish="Your citizens want beer"
        rows={sampleSheetRows}
        others={13}
      />
    </div>
  </WorldBackdrop>
);
