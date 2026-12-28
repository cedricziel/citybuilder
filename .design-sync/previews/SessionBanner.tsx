import { SessionBanner, WorldBackdrop } from "@citybuilder/ui";

const OnMap = ({ children }: { children: React.ReactNode }) => (
  <WorldBackdrop width={460} height={110} zoom={2}>
    <div style={{ padding: "16px 24px", display: "flex", justifyContent: "center" }}>{children}</div>
  </WorldBackdrop>
);

export const NewAge = () => (
  <OnMap>
    <SessionBanner title="The Renaissance age begins" description="Printing, trade and tall stuccoed fronts." />
  </OnMap>
);

export const FuelOut = () => (
  <OnMap>
    <SessionBanner title="Steam engine is out of coal" description="Its effects stop until carriers bring more." />
  </OnMap>
);

export const IdleGood = () => (
  <OnMap>
    <SessionBanner title="Nothing uses your planks" description="Build a house for it, or sell planks at the town center's market." />
  </OnMap>
);

export const DeficitHint = () => (
  <WorldBackdrop width={460} height={170} zoom={2}>
    <div style={{ padding: "16px 24px", display: "flex", justifyContent: "center" }}>
      <SessionBanner
        title="In the red: upkeep $24 vs tax $8"
        description="Residents pay tax only when fed. Build a farm, fill your houses, and sell surplus at the town center's market."
        onResume={() => {}}
      />
    </div>
  </WorldBackdrop>
);

export const LoadedBackup = () => (
  <WorldBackdrop width={460} height={170} zoom={2}>
    <div style={{ padding: "16px 24px", display: "flex", justifyContent: "center" }}>
      <SessionBanner
        title="Loaded an earlier save"
        description="The latest save of Saltmere was damaged. You are playing from the save before it, made today at 14:32."
        onResume={() => {}}
      />
    </div>
  </WorldBackdrop>
);

export const Monument = () => (
  <OnMap>
    <SessionBanner title="The monument is complete" description="Taxes rise by 10%." />
  </OnMap>
);

export const KeptTwiceDuringPlay = () => (
  <OnMap>
    <SessionBanner title="Both towns are kept" description="Another Apple TV played Saltmere. You go on in “Saltmere 2”." />
  </OnMap>
);

export const OfferFromNeighbour = () => (
  <WorldBackdrop width={460} height={130} zoom={2}>
    <div style={{ padding: "16px 24px", display: "flex", justifyContent: "center" }}>
      <SessionBanner
        title="Tidemoor wants 23 planks"
        description="Planks for a neighbour, by Spring 1205. Your own ship has to bring it. Pays $73 and 2 favour towards better prices. Accept it under &quot;Orders&quot; in the menu before winter."
      />
    </div>
  </WorldBackdrop>
);

export const OfferFromNeighbourGerman = () => (
  <WorldBackdrop width={460} height={130} zoom={2}>
    <div style={{ padding: "16px 24px", display: "flex", justifyContent: "center" }}>
      <SessionBanner
        title="Tidenmoor fragt an: 23 Bretter"
        description="Bretter für die Nachbarn, bis Frühling 1205. Dein eigenes Schiff muss die Ware bringen. Lohn: $73 und 2 Gunst. Vor dem Winter unter „Aufträge“ im Menü annehmen."
      />
    </div>
  </WorldBackdrop>
);
