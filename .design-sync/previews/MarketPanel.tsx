import { MarketPanel, WorldBackdrop, sampleMarketRows } from "@citybuilder/ui";

const OnMap = ({ children, h = 300 }: { children: React.ReactNode; h?: number }) => (
  <WorldBackdrop width={460} height={h} zoom={2}>
    <div style={{ position: "absolute", left: 16, top: 16 }}>{children}</div>
  </WorldBackdrop>
);

export const TownCenter = () => (
  <OnMap>
    <MarketPanel rows={sampleMarketRows} />
  </OnMap>
);

export const OtherGoods = () => (
  <OnMap h={380}>
    <MarketPanel
      rows={sampleMarketRows.slice(0, 2)}
      otherRows={[
        { good: "tea", text: "Tea — sell $14 (8 left)", sellable: true, canSell: false },
        { good: "coffee", text: "Coffee — sell $16 (8 left)", sellable: true, canSell: false },
      ]}
      showOtherGoods
    />
  </OnMap>
);

const beer = { good: "beer" as const, text: "Beer — buy $32 (8 left) · sell $8 (20 left)", buyable: true, sellable: true };

// An island game's home town center: the delivery under the beer row.
export const RegularDelivery = () => (
  <OnMap h={340}>
    <MarketPanel rows={[{ ...beer, delivery: { on: false, detail: "Up to 3 each season, $32 each" } }]} />
  </OnMap>
);

export const ShortDelivery = () => (
  <OnMap h={340}>
    <div style={{ width: 220 }}>
      <MarketPanel narrow rows={[{ ...beer, delivery: { on: true, detail: "2 of 7 came: treasury stays above $500" } }]} />
    </div>
  </OnMap>
);
