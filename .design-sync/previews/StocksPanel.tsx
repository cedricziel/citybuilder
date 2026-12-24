import { StocksPanel, WorldBackdrop } from "@citybuilder/ui";

const stocks = [
  { good: "wood" as const, count: 42 },
  { good: "planks" as const, count: 4 },
  { good: "food" as const, count: 31 },
  { good: "grain" as const, count: 12 },
  { good: "flour" as const, count: 0, short: true },
  { good: "bread" as const, count: 0, short: true },
  { good: "tools" as const, count: 3 },
  { good: "wine" as const, count: 0 },
  { good: "tea" as const, count: 0 },
];

export const WhatMatters = () => (
  <WorldBackdrop width={390} height={220} zoom={2}>
    <div style={{ padding: 8 }}>
      <StocksPanel island="Greenhold" stocks={stocks} />
    </div>
  </WorldBackdrop>
);

export const AllGoods = () => (
  <WorldBackdrop width={390} height={220} zoom={2}>
    <div style={{ padding: 8 }}>
      <StocksPanel island="Greenhold" stocks={stocks} all />
    </div>
  </WorldBackdrop>
);
