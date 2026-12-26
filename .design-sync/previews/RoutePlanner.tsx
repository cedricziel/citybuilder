import { RoutePlanner, WorldBackdrop } from "@citybuilder/ui";

const german = {
  title: "Neue Route",
  ports: "Häfen",
  yours: "Deine Häfen",
  neighbours: "Nachbarstädte",
  undo: "Rückgängig",
  cancel: "Abbrechen",
  commit: "Übernehmen",
  goods: "Waren",
  noGoods: "Noch keine Waren",
};

const ports = [
  { name: "Ashford" },
  { name: "Mosshold", colour: "#B03A2E" },
  { name: "Bay of Knives", colour: "#2E6DB4" },
];

const germanPorts = [
  { name: "Eschenfurt" },
  { name: "Moosburg", colour: "#B03A2E" },
  { name: "Messerbucht", colour: "#2E6DB4" },
];

const yours = { name: "Your port on Ashford" };
const rival = { name: "Mosshold's port" };

export const PortsByName = () => (
  <WorldBackdrop width={402} height={460} zoom={2}>
    <div style={{ position: "absolute", left: 12, right: 12, bottom: 12 }}>
      <RoutePlanner stops={[yours]} message="Tap ports and water to add stops." ports={ports} portsOpen />
    </div>
  </WorldBackdrop>
);

export const AsksForGoods = () => (
  <WorldBackdrop width={402} height={320} zoom={2}>
    <div style={{ position: "absolute", left: 12, right: 12, bottom: 12 }}>
      <RoutePlanner stops={[yours, rival]} message="What should the ship carry? Tap Goods." ports={ports} />
    </div>
  </WorldBackdrop>
);

export const GoodsChosen = () => (
  <WorldBackdrop width={402} height={320} zoom={2}>
    <div style={{ position: "absolute", left: 12, right: 12, bottom: 12 }}>
      <RoutePlanner
        stops={[
          { ...yours, goods: ["Load 20 wood", "Unload 20 planks"] },
          { ...rival, goods: ["Buy 20 planks · $10 each"] },
        ]}
        message="Ready. Tap ports and water to add more stops."
        ports={ports}
      />
    </div>
  </WorldBackdrop>
);

export const CommitRefused = () => (
  <WorldBackdrop width={402} height={320} zoom={2}>
    <div style={{ position: "absolute", left: 12, right: 12, bottom: 12 }}>
      <RoutePlanner stops={[yours, rival]} message="No goods yet: the ship would sail empty." warning ports={ports} />
    </div>
  </WorldBackdrop>
);

export const German = () => (
  <WorldBackdrop width={375} height={460} zoom={2}>
    <div style={{ position: "absolute", left: 12, right: 12, bottom: 12 }}>
      <RoutePlanner
        words={german}
        stops={[
          { name: "Dein Hafen auf Eschenfurt", goods: ["20 Holz laden", "und 2 weitere"] },
          { name: "Hafen von Moosburg", goods: ["20 Bretter kaufen · je $10"] },
          { name: "Hafen von Messerbucht" },
          { name: "Dein Hafen auf Eschenfurt" },
        ]}
        message="Was soll das Schiff laden? Tippe auf Waren."
        ports={germanPorts}
      />
    </div>
  </WorldBackdrop>
);
