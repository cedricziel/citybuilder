import { ToolStrip, RejectionBanner, WorldBackdrop } from "@citybuilder/ui";

const OnMap = ({ children, h = 90 }: { children: React.ReactNode; h?: number }) => (
  <WorldBackdrop width={700} height={h} zoom={2}>
    <div style={{ position: "absolute", left: 16, right: 16, bottom: 16, display: "flex", flexDirection: "column", alignItems: "center", gap: 8 }}>
      {children}
    </div>
  </WorldBackdrop>
);

export const House = () => (
  <OnMap>
    <ToolStrip tool="House" art="house" cost={50} hint="Tap to position, then tap ✓ to place · No farm yet: residents need food" materials={[{ good: "planks", have: 18, need: 4 }]} />
  </OnMap>
);

export const Lumberjack = () => (
  <OnMap>
    <ToolStrip tool="Lumberjack" art="lumberjack-hut" cost={80} hint="Tap to position, then tap ✓ to place · 18 trees in reach" />
  </OnMap>
);

export const MissingMaterials = () => (
  <OnMap h={140}>
    <RejectionBanner message="Not enough planks" />
    <ToolStrip
      tool="Warehouse"
      art="warehouse"
      cost={200}
      hint="Click or drag to place warehouse"
      materials={[
        { good: "planks", have: 3, need: 6, status: "queueable" },
        { good: "wood", have: 0, need: 2 },
      ]}
    />
  </OnMap>
);

/** A small iPhone: the materials take their own row. */
export const Phone = () => (
  <WorldBackdrop width={375} height={130} zoom={2}>
    <div style={{ position: "absolute", left: 8, right: 8, bottom: 16, display: "flex", flexDirection: "column", alignItems: "center" }}>
      <ToolStrip
        tool="Granary"
        art="granary"
        cost={120}
        hint="Tap, then ✓ · Upkeep $1 per collection"
        materials={[
          { good: "wood", have: 999_000, need: 4 },
          { good: "planks", have: 999_000, need: 4 },
        ]}
      />
    </div>
  </WorldBackdrop>
);

export const Demolish = () => (
  <OnMap>
    <ToolStrip tool="Demolish" hint="Tap what you want to remove" />
  </OnMap>
);

const roadLines = ["No road here yet. It won’t work without one.", "This road doesn’t reach the town center."];
const roadLinesGerman = ["Noch keine Straße. Ohne sie geht hier nichts.", "Diese Straße erreicht das Rathaus nicht."];
const wood = [{ good: "wood" as const, have: 18, need: 2 }];

/** Beside a road: as wide as with the line. */
export const BesideTheRoad = () => (
  <OnMap>
    <ToolStrip tool="Farm" art="farm" cost={60} hint="Click or drag to place farm" roadReserve={roadLines} materials={wood} />
  </OnMap>
);

export const NoRoad = () => (
  <OnMap h={110}>
    <ToolStrip tool="Farm" art="farm" cost={60} hint="Click or drag to place farm" roadLine={roadLines[0]} roadReserve={roadLines} materials={wood} />
  </OnMap>
);

export const NoRoadGerman = () => (
  <OnMap h={110}>
    <ToolStrip tool="Hof" art="farm" cost={60} hint="Klicke oder ziehe, um Hof zu bauen" roadLine={roadLinesGerman[0]} roadReserve={roadLinesGerman} materials={wood} />
  </OnMap>
);
