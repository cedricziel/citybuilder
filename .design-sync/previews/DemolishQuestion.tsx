import { DemolishQuestion, WorldBackdrop } from "@citybuilder/ui";

const OnMap = ({ children, width = 402 }: { children: React.ReactNode; width?: number }) => (
  <WorldBackdrop width={width} height={200} zoom={2}>
    <div style={{ position: "absolute", left: 8, right: 8, bottom: 8 }}>{children}</div>
  </WorldBackdrop>
);

export const Roads = () => (
  <OnMap width={375}>
    <DemolishQuestion title="Demolish 3 road tiles?" message="You get $6 back." />
  </OnMap>
);

export const Building = () => (
  <OnMap>
    <DemolishQuestion title="Demolish Sawmill?" message="You get $60 back." />
  </OnMap>
);
