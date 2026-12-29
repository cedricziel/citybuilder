import { IslandList } from "@citybuilder/ui";

const islands = [
  { name: "Ashford", detail: "Home · 64 residents" },
  { name: "Kelpwall", detail: "Your island · hops grow here" },
  { name: "Stillwick", detail: "Your island" },
  { name: "Bay of Knives", detail: "Rival · buys and sells at its port", colour: "#b03a2e" },
];

export const AfterNotNow = () => (
  <IslandList
    width={402}
    height={640}
    wish={{ title: "Your citizens want beer", detail: "Hops grow on Kelpwall", good: "beer" }}
    islands={islands}
    ships={[{ name: "Ship 1", detail: "At anchor. Ashford and Kelpwall need a port." }]}
  />
);

export const WhileHopsSail = () => (
  <IslandList
    width={402}
    height={720}
    islands={islands}
    ships={[{ name: "Ship 1", detail: "40 hops, from Kelpwall to Ashford", stop: true }]}
    routes={[{ title: "Route 2", stops: "Your port (3, 4) → Your port (24, 7)", status: "Paused · 0 ships" }]}
    idleShips="0 idle ships. Or tap a port and choose Route from here."
  />
);

export const WhileHeld = () => (
  <IslandList
    width={402}
    height={720}
    held
    islands={islands}
    ships={[{ name: "Ship 1", detail: "At anchor" }]}
    routes={[{ title: "Route 2", stops: "Your port (3, 4) → Your port (24, 7)", status: "Active · 0 ships" }]}
    idleShips="1 idle ship. Or tap a port and choose Route from here."
  />
);

const rest = [
  { name: "Ashford", detail: "Home · 64 residents" },
  { name: "Kelpwall", detail: "Your island · hops grow here" },
];
const rival = { name: "Bay of Knives", detail: "Rival · buys and sells at its port", colour: "#b03a2e" };

export const AnIslandToSettle = () => (
  <IslandList
    width={402}
    height={720}
    ready={{ title: "You can settle Stillwick", detail: "Old forest: wood that grows back" }}
    islands={[...rest, { name: "Stillwick", detail: "Nobody lives here · old forest", colour: "#fff", price: "$10,000" }, rival]}
    ships={[{ name: "Ship 1", detail: "At anchor" }]}
  />
);

export const SettlersSailing = () => (
  <IslandList
    width={402}
    height={640}
    islands={[...rest, rival]}
    ships={[
      { name: "Ship 1", detail: "At anchor" },
      { name: "Ship 2", detail: "Settlers sail to Stillwick", callBack: "Call back" },
    ]}
  />
);
