import { RoutePlanner, WorldBackdrop } from "@citybuilder/ui";

const german = {
  title: "Neue Route",
  ports: "Häfen",
  yours: "Deine Häfen",
  neighbours: "Nachbarstädte",
  undo: "Rückgängig",
  cancel: "Abbrechen",
  commit: "Übernehmen",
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

export const PortsByName = () => (
  <WorldBackdrop width={402} height={460} zoom={2}>
    <div style={{ position: "absolute", left: 12, right: 12, bottom: 12 }}>
      <RoutePlanner stops={["Your port (26, 73)"]} message="Tap ports and water to add stops." ports={ports} portsOpen />
    </div>
  </WorldBackdrop>
);

export const AroundTheLand = () => (
  <WorldBackdrop width={402} height={240} zoom={2}>
    <div style={{ position: "absolute", left: 12, right: 12, bottom: 12 }}>
      <RoutePlanner
        stops={["Your port (26, 73)", "Sea", "Mosshold's port"]}
        message="Tap ports and water to add stops."
        ports={[ports[0]!, ports[2]!]}
      />
    </div>
  </WorldBackdrop>
);

export const German = () => (
  <WorldBackdrop width={375} height={460} zoom={2}>
    <div style={{ position: "absolute", left: 12, right: 12, bottom: 12 }}>
      <RoutePlanner
        words={german}
        stops={["Dein Hafen (26, 73)"]}
        message="Tippe auf Häfen und Wasser, um Halte zu setzen."
        ports={germanPorts}
        portsOpen
      />
    </div>
  </WorldBackdrop>
);
