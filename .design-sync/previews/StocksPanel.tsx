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

const planks = {
  good: "planks" as const,
  count: 0,
  short: true,
  columns: ["This season", "Last season"],
  sections: [
    {
      title: "Came in",
      rows: [
        { label: "Made", figures: [0, 14] },
        { label: "Bought", figures: [10, 0] },
      ],
    },
    {
      title: "Used by",
      rows: [
        { label: "Houses", figures: [17, 16] },
        { label: "Building sites", figures: [0, 4] },
      ],
    },
  ],
  waiting: { text: "1 building site waits for 4 planks", building: "house" as const },
  allIslands: true,
};

export const WhoUsedAGood = () => (
  <WorldBackdrop width={390} height={420} zoom={2}>
    <div style={{ padding: 8 }}>
      <StocksPanel island="Greenhold" stocks={stocks} page={planks} />
    </div>
  </WorldBackdrop>
);
