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

export const Trees = () => (
  <OnMap width={375}>
    <DemolishQuestion title="Remove 6 trees?" message="You get all $150 back." confirmLabel="Remove" cancelLabel="Keep" />
  </OnMap>
);

export const TreesInGerman = () => (
  <OnMap width={375}>
    <DemolishQuestion
      title="6 Bäume entfernen?"
      message="Du bekommst die ganzen $150 zurück."
      confirmLabel="Entfernen"
      cancelLabel="Behalten"
    />
  </OnMap>
);

export const RoadsAndTrees = () => (
  <OnMap width={375}>
    <DemolishQuestion title="Remove 3 road tiles and 2 trees?" message="You get $56 back." confirmLabel="Remove" />
  </OnMap>
);
