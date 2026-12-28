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
    <PlacementBar name="House" art="house" cost={50} materials={[{ good: "planks", have: 18, need: 4 }]} reason="Already here: Sawmill" />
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
      reason="Already here: Sawmill"
    />
  </OnMap>
);

export const RoadGapTooFar = () => (
  <OnMap width={375}>
    <PlacementBar name="Too far away" note="to the warehouse" art="road" offersOthers={false} confirmLabel="Build" confirmOff />
  </OnMap>
);

export const NoRoad = () => (
  <OnMap width={375}>
    <PlacementBar
      name="Farm"
      art="farm"
      cost={60}
      materials={[{ good: "wood", have: 18, need: 2 }]}
      roadLine="No road here yet. It won’t work without one."
    />
  </OnMap>
);

export const NoRoadGerman = () => (
  <OnMap width={320}>
    <PlacementBar
      name="Hof"
      art="farm"
      cost={60}
      materials={[{ good: "wood", have: 0, need: 2 }]}
      roadLine="Noch keine Straße. Ohne sie geht hier nichts."
    />
  </OnMap>
);

export const ItsRoadNext = () => (
  <OnMap width={375}>
    <PlacementBar
      nextLine="Next: its road"
      name="3 tiles missing"
      note="to the town center"
      art="road"
      cost={15}
      offersOthers={false}
      confirmLabel="Build"
    />
  </OnMap>
);

export const ItsRoadNextGerman = () => (
  <OnMap width={320}>
    <PlacementBar
      nextLine="Als Nächstes: die Straße"
      name="3 Felder fehlen"
      note="zum Rathaus"
      art="road"
      cost={15}
      offersOthers={false}
      confirmLabel="Bauen"
    />
  </OnMap>
);
