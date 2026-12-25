import { Inspector, RivalMarketPanel, WorldBackdrop } from "@citybuilder/ui";

const OnMap = ({ children }: { children: React.ReactNode }) => (
  <WorldBackdrop width={460} height={260} zoom={2}>
    <div style={{ position: "absolute", left: 16, top: 16, display: "flex", flexDirection: "column", gap: 8 }}>{children}</div>
  </WorldBackdrop>
);

export const RivalPort = () => (
  <OnMap>
    <Inspector title="Port" art="port-s" lines={[]} details={[]} expanded />
    <RivalMarketPanel
      sells={[{ good: "wood", amount: "12 available", price: "$5" }]}
      buys={[{ good: "tools", amount: "wants 20", price: "$22" }]}
    />
  </OnMap>
);

export const Empty = () => (
  <OnMap>
    <RivalMarketPanel sells={[]} buys={[]} />
  </OnMap>
);
