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
