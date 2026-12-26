import { PlacementBar, WorldBackdrop } from "@citybuilder/ui";

const OnMap = ({ children, width = 402 }: { children: React.ReactNode; width?: number }) => (
  <WorldBackdrop width={width} height={130} zoom={2}>
    <div style={{ position: "absolute", left: 8, right: 8, bottom: 8 }}>{children}</div>
  </WorldBackdrop>
);

export const Valid = () => (
  <OnMap>
    <PlacementBar name="House" art="house" cost={50} materials={[{ good: "planks", have: 18, need: 4 }]} />
  </OnMap>
);

export const WillWait = () => (
  <OnMap>
    <PlacementBar name="House" art="house" cost={50} materials={[{ good: "planks", have: 0, need: 4 }]} />
  </OnMap>
);

export const Refused = () => (
  <OnMap>
    <PlacementBar name="House" art="house" cost={50} materials={[{ good: "planks", have: 18, need: 4 }]} reason="Tile occupied" />
  </OnMap>
);

export const MissingMaterials = () => (
  <OnMap width={375}>
    <PlacementBar
      name="Warehouse"
      art="warehouse"
      cost={200}
      materials={[
        { good: "planks", have: 4, need: 6 },
        { good: "wood", have: 8, need: 2 },
      ]}
      reason="Needs 2 more planks"
    />
  </OnMap>
);

export const RoadGap = () => (
  <OnMap>
    <PlacementBar name="2 tiles missing" note="to the town center" art="road" cost={10} offersOthers={false} confirmLabel="Build" />
  </OnMap>
);

export const RoadGapBlocked = () => (
  <OnMap width={375}>
    <PlacementBar
      name="The way is blocked"
      note="to the town center"
      art="road"
      offersOthers={false}
      confirmLabel="Build"
      reason="Tile occupied"
    />
  </OnMap>
);

export const RoadGapTooFar = () => (
  <OnMap width={375}>
    <PlacementBar name="Too far away" note="to the warehouse" art="road" offersOthers={false} confirmLabel="Build" confirmOff />
  </OnMap>
);
