import { Inspector, WorldBackdrop } from "@citybuilder/ui";

const OnMap = ({ children, h = 300 }: { children: React.ReactNode; h?: number }) => (
  <WorldBackdrop width={460} height={h} zoom={2}>
    <div style={{ position: "absolute", left: 16, top: 16 }}>{children}</div>
  </WorldBackdrop>
);

export const House = () => (
  <OnMap h={260}>
    <Inspector
      title="House"
      art="house-tier2"
      tier="Citizens"
      residentsFill={0.75}
      needs={[
        { good: "food", met: true },
        { good: "planks", met: false },
      ]}
      lines={["Residents: 6/8", "Next: Merchants need bread, tools, cloth, beer"]}
    />
  </OnMap>
);

export const HouseWithoutBeer = () => (
  <OnMap h={290}>
    <Inspector
      title="House"
      art="house-tier2"
      tier="Citizens"
      residentsFill={0.75}
      shortage={{
        lead: "Only beer is missing to move up.",
        reason: "The market is sold out until spring. Hops grow on Kelpwall.",
        action: "Show me Kelpwall",
      }}
      needs={[
        { good: "food", met: true },
        { good: "planks", met: true },
        { good: "beer", met: false },
      ]}
      lines={["Residents: 6/8"]}
    />
  </OnMap>
);

export const HouseDetails = () => (
  <OnMap h={320}>
    <Inspector
      title="House"
      art="house"
      tier="Peasants"
      residentsFill={0.5}
      needs={[{ good: "food", met: false }]}
      lines={["Residents: 2/4", "Next: Citizens need planks"]}
      details={["Stock: food 0/2", "Market: town center, 8 road tiles", "Residents leave in 0:15"]}
      expanded
      problem="Short of food: residents will leave"
    />
  </OnMap>
);

export const SiteWaiting = () => (
  <OnMap h={260}>
    <Inspector
      title="House"
      art="house"
      progress={0}
      wait={{
        missing: [{ good: "planks", have: 0, need: 4 }],
        help: "Not made on this island. Buy some at the market, or build: Sawmill.",
        toMarket: true,
      }}
      lines={[]}
    />
  </OnMap>
);

export const SiteBehindAnOlderOne = () => (
  <OnMap h={220}>
    <Inspector
      title="Physician"
      progress={0}
      wait={{
        missing: [
          { good: "wood", have: 1, need: 2 },
          { good: "planks", have: 0, need: 3 },
        ],
        help: "Made on this island. An older building site is served first.",
      }}
      lines={[]}
    />
  </OnMap>
);

export const TownCenter = () => (
  <OnMap h={220}>
    <Inspector title="Town center" lines={["Supplies 5 houses, up to 18 road tiles away", "Porters: 1 of 2 out"]} />
  </OnMap>
);

export const NextTier = () => (
  <OnMap h={220}>
    <Inspector
      title="House"
      art="house"
      tier="Peasants"
      residentsFill={0.5}
      needs={[{ good: "food", met: true }]}
      lines={["Residents: 2/4", "Next: Citizens need planks"]}
    />
  </OnMap>
);

export const OutputStuck = () => (
  <OnMap h={240}>
    <Inspector
      title="Bakery"
      art="bakery"
      recipe={{ inputs: [{ good: "flour", amount: 1 }], outputs: [{ good: "bread", amount: 1 }] }}
      lines={[]}
      problem="Output stuck: no room for bread"
    />
  </OnMap>
);

export const Gatherer = () => (
  <OnMap h={220}>
    <Inspector
      title="Lumberjack"
      art="lumberjack-hut"
      recipe={{ inputs: [], outputs: [{ good: "wood", amount: 1 }] }}
      lines={["Trees in reach: 9"]}
    />
  </OnMap>
);

export const UnderConstruction = () => (
  <OnMap h={220}>
    <Inspector
      title="Sawmill"
      art="sawmill"
      recipe={{ inputs: [{ good: "wood", amount: 1 }], outputs: [{ good: "planks", amount: 1 }] }}
      progress={0.2}
      lines={[]}
      problem="No road: connect it to a road"
    />
  </OnMap>
);

export const RoadNotice = () => (
  <OnMap h={280}>
    <Inspector
      title="Sawmill"
      art="sawmill"
      recipe={{ inputs: [{ good: "wood", amount: 1 }], outputs: [{ good: "planks", amount: 1 }] }}
      lines={[]}
      problem="Its road doesn't reach a warehouse, marketplace or the town center"
      showRoadGap="Show me"
    />
  </OnMap>
);

export const Gallery = () => (
  <OnMap h={220}>
    <Inspector
      title="Gallery"
      art="gallery"
      lines={[]}
      commission={{ title: "Commission art ($200)", enabled: true }}
    />
  </OnMap>
);

export const Caravanserai = () => (
  <OnMap h={220}>
    <Inspector
      title="Caravanserai"
      art="caravanserai"
      lines={["Next caravan in 0:42", "Serving coffee"]}
      exportPicker={{ options: ["None", "Tea", "Coffee", "Wine"], selected: "Tea" }}
    />
  </OnMap>
);

const port = { title: "Port", art: "port-s" as const, place: "Kelpwall, your island", lines: [] };

export const PortBringHome = () => (
  <OnMap h={240}>
    <Inspector
      {...port}
      port={{ heading: "Bring home to Ashford", main: { good: "hops", title: "Bring hops home", waiting: "12 waiting" }, otherGoods: true }}
    />
  </OnMap>
);

export const PortSailing = () => (
  <OnMap h={320}>
    <Inspector
      {...port}
      port={{
        voyage: { good: "hops", title: "Hops sail to Ashford", detail: "Ship 1 · 40 hops on board" },
        main: { good: "wood", title: "Bring wood home too", waiting: "28 waiting" },
      }}
    />
  </OnMap>
);

export const PortStopping = () => (
  <OnMap h={260}>
    <Inspector
      {...port}
      port={{ voyage: { good: "hops", title: "Hops sail to Ashford", detail: "Ship 1 · 40 hops on board", stopping: true } }}
    />
  </OnMap>
);

export const PortNeedsHomePort = () => (
  <OnMap h={240}>
    <Inspector {...port} port={{ message: "Ashford needs a port first.", showMe: "Show me" }} />
  </OnMap>
);

export const PortNoShip = () => (
  <OnMap h={260}>
    <Inspector {...port} port={{ message: "You have no ship yet.", showMe: "Show me a place for a shipyard" }} />
  </OnMap>
);

export const PortShowShipyard = () => (
  <OnMap h={260}>
    <Inspector
      {...port}
      port={{
        message: "Your ship is busy with the hops from Stillwick. Order another one at your shipyard.",
        showMe: "Show me the shipyard",
      }}
    />
  </OnMap>
);

const yard = {
  title: "Shipyard",
  art: "shipyard-s" as const,
  recipe: { inputs: [{ good: "wood" as const, amount: 20 }, { good: "planks" as const, amount: 10 }], outputs: [], ships: 1 },
  lines: [],
};
const orderShip = { button: "Order a ship", subtitle: "20 wood, 10 planks", order: true };

export const ShipyardNoOrder = () => (
  <OnMap h={280}>
    <Inspector {...yard} shipyard={{ line: "No ship on order", ...orderShip }} />
  </OnMap>
);

export const ShipyardWaiting = () => (
  <OnMap h={300}>
    <Inspector {...yard} shipyard={{ line: "Ship on order", button: "Cancel the order" }} problem="Waiting for wood" />
  </OnMap>
);

export const ShipyardBuilding = () => (
  <OnMap h={280}>
    <Inspector {...yard} shipyard={{ line: "Ship ready in 0:14", button: "Cancel the order" }} />
  </OnMap>
);

export const ShipyardGameOver = () => (
  <OnMap h={280}>
    <Inspector {...yard} shipyard={{ line: "No ship on order", ...orderShip, subtitle: "The game is over", enabled: false }} />
  </OnMap>
);

// The town center's card has the Market button in place of Details.
export const TownCenterMarket = () => (
  <OnMap h={260}>
    <Inspector
      title="Town center"
      art="town-center"
      lines={["Supplies 1 house, up to 18 road tiles away", "Porters: 0 of 1 out"]}
      market={{ icon: "beer", wish: "Your citizens want beer" }}
    />
  </OnMap>
);

export const TownCenterMarketOver = () => (
  <OnMap h={260}>
    <Inspector
      title="Town center"
      art="town-center"
      lines={["Supplies 1 house, up to 18 road tiles away", "Porters: 0 of 1 out"]}
      market={{ wish: "The game is over", enabled: false }}
    />
  </OnMap>
);

const hungry = { art: "house" as const, residentsFill: 0.75, needs: [{ good: "food" as const, met: false }] };

export const HungryInWinter = () => (
  <OnMap h={280}>
    <Inspector
      {...hungry}
      title="House"
      tier="Citizens"
      lines={["Residents: 6/8"]}
      problem="Short of food: farms give half in winter"
    />
  </OnMap>
);

export const HungryInWinterGerman = () => (
  <OnMap h={300}>
    <Inspector
      {...hungry}
      title="Haus"
      tier="Bürger"
      lines={["Bewohner: 6/8"]}
      problem="Mangel an Nahrung: Im Winter geben Höfe nur die Hälfte"
    />
  </OnMap>
);

export const Lumberjack = () => (
  <OnMap h={200}>
    <Inspector title="Lumberjack" art="lumberjack-hut" lines={["Trees in reach: 0", "Waits for the forester's next tree"]} />
  </OnMap>
);

export const Forester = () => (
  <OnMap h={200}>
    <Inspector
      title="Forester"
      art="forester"
      lines={["Open grass in reach: 12", "Plants a tree every 5 s, every 10 s in winter"]}
    />
  </OnMap>
);
