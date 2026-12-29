import { GameScreen, GoalsPanel, StandingsPanel, gatherDrawerTiles } from "@citybuilder/ui";

const W = 860;
const H = 600;

export const Inspecting = () => (
  <GameScreen
    width={W}
    height={H}
    world={{ selected: { x: 3, y: 6 } }}
    inspector={{
      title: "House",
      art: "house",
      tier: "Peasants",
      residentsFill: 0.66,
      needs: [{ good: "food", met: true }],
      lines: ["Residents: 4/6", "Next: Citizens need planks"],
      details: ["Stock: food 2/2"],
    }}
  />
);

export const GatherDrawer = () => (
  <GameScreen width={W} height={H} drawer={{ category: "Gather", tiles: gatherDrawerTiles }} />
);

export const PlacingHouse = () => (
  <GameScreen
    width={W}
    height={H}
    tool={{
      tool: "House",
      art: "house",
      cost: 50,
      hint: "Tap to position, then tap ✓ to place",
      materials: [{ good: "planks", have: 18, need: 4 }],
    }}
    placing={{ art: "house", valid: true }}
  />
);

const catchment = (() => {
  const tiles = [];
  for (let y = 1; y <= 8; y++) for (let x = 1; x <= 8; x++) if (Math.abs(x - 4.5) + Math.abs(y - 4.5) <= 4) tiles.push({ x, y });
  return tiles;
})();

export const PlacingLumberjack = () => (
  <GameScreen
    width={W}
    height={H}
    tool={{ tool: "Lumberjack", art: "lumberjack-hut", cost: 80, hint: "Tap to position, then tap ✓ to place · 3 trees in reach" }}
    placing={{ art: "lumberjack-hut", valid: true, count: { text: "3 trees in reach", tone: "low" }, area: { tiles: catchment } }}
  />
);

export const StocksAndFirstSteps = () => (
  <GameScreen width={W} height={H} stocksOpen firstSteps={{ ledger: { tax: 8, upkeep: 24 } }} />
);

export const PadNextGoal = () => <GameScreen width={W} height={H} nextGoal={{}} />;

export const DeficitHint = () => (
  <GameScreen
    width={W}
    height={H}
    paused
    banner={{
      title: "In the red: upkeep $24 vs tax $8",
      description: "Residents pay tax only when fed. Build a farm, fill your houses, and sell surplus at the town center's market.",
      onResume: () => {},
    }}
  />
);

// 900pt is the narrowest window the Mac app allows.
export const MacRejection = () => (
  <GameScreen
    width={900}
    height={H}
    device="mac"
    rejection="Needs a road"
    tool={{ tool: "Sawmill", art: "sawmill", cost: 120, hint: "Click or drag to place sawmill", materials: [{ good: "wood", have: 2, need: 4 }] }}
    world={{ season: "autumn" }}
  />
);

export const PortraitDock = () => <GameScreen width={430} height={H + 60} device="phone" coachmark />;

export const PhoneTopRow = () => (
  <GameScreen
    width={375}
    height={667}
    device="phone"
    hud={{ date: "Autumn 1203", money: "$999,085", population: "248", island: "Greenhold" }}
    firstSteps={{ collapsed: true, ledger: { tax: 0, upkeep: 0 } }}
  />
);

export const PhoneLandscapeMenus = () => (
  <GameScreen
    width={667}
    height={375}
    device="phone"
    hud={{ date: "Autumn 1203", money: "$999,085", population: "248", island: "Greenhold" }}
    menu={{ standings: true, routes: true }}
  />
);

export const Rivals = () => (
  <GameScreen
    width={W}
    height={H}
    menu={{ standings: true, routes: true }}
    sheet={
      <StandingsPanel
        rows={[
          { name: "You", colour: "player", population: "84", age: "Medieval", wealth: "$1,250", player: true },
          { name: "Ravenmoor", colour: "crimson", population: "62", age: "Medieval", wealth: "$940" },
          { name: "Saltmere", colour: "azure", population: "40", age: "Antiquity", wealth: "$610" },
        ]}
      />
    }
  />
);

export const GoalsSheet = () => (
  <GameScreen
    width={W}
    height={H}
    sheet={<GoalsPanel goals={[{ text: "Residents 32/40", met: false }, { text: "Bread 20/20", met: true }]} />}
  />
);

export const PhonePlacing = () => (
  <GameScreen
    width={430}
    height={H + 60}
    device="phone"
    placing={{
      art: "house",
      valid: false,
      reason: "Already here: Sawmill",
      bar: { name: "House", cost: 50, materials: [{ good: "planks", have: 18, need: 4 }] },
    }}
  />
);

const granary = {
  tool: "Granary",
  art: "granary",
  cost: 90,
  hint: "Tap to position, then tap ✓ to place",
  materials: [
    { good: "wood", have: 42, need: 6 },
    { good: "planks", have: 18, need: 4 },
  ],
} as const;

/** The undo pill sits directly above the strip, under a rejection. */
export const PadUndo = () => (
  <GameScreen tool={{ ...granary, materials: [...granary.materials] }} undo={{ title: "Granary placed · $90" }} rejection="Needs a road" />
);

export const PhoneUndoSideways = () => (
  <GameScreen
    width={667}
    height={375}
    device="phone"
    tool={{ ...granary, materials: [...granary.materials] }}
    undo={{ title: "Granary placed · $90" }}
  />
);

// A sawmill's road stops two tiles short of the town center's.
const gapTown = [
  { art: "town-center", x: 7, y: 6 },
  { art: "road", x: 3, y: 9 },
  { art: "road", x: 4, y: 9 },
  { art: "road", x: 7, y: 9 },
  { art: "road", x: 8, y: 9 },
  { art: "road", x: 9, y: 9 },
  { art: "sawmill", x: 3, y: 7 },
] as const;

const gapWorld = (blocked: boolean) => ({
  buildings: [...gapTown, ...(blocked ? [{ art: "house", x: 6, y: 9 } as const] : [])],
  center: { x: 5.5, y: 8 },
  season: "winter" as const,
  night: true,
  roadGap: {
    own: [{ x: 3, y: 9 }, { x: 4, y: 9 }],
    joined: [{ x: 7, y: 9 }, { x: 8, y: 9 }, { x: 9, y: 9 }],
    missing: [{ x: 5, y: 9 }, { x: 6, y: 9 }],
    blocked: blocked ? [{ x: 6, y: 9 }] : [],
  },
});

export const PhoneRoadGap = () => (
  <GameScreen
    width={402}
    height={H + 60}
    device="phone"
    world={gapWorld(false)}
    roadGapBar={{ name: "2 tiles missing", note: "to the town center", cost: 10 }}
  />
);

export const PadRoadGapBlocked = () => (
  <GameScreen
    width={W}
    height={H}
    world={gapWorld(true)}
    roadGapBar={{ name: "The way is blocked", note: "to the town center", reason: "Already here: Sawmill" }}
  />
);

export const TheSettlersLanded = () => (
  <GameScreen
    width={W}
    height={H}
    note={{ kind: "landed", title: "Your settlers have landed", text: "They are building a town center on Stillwick.", action: "Watch" }}
  />
);
