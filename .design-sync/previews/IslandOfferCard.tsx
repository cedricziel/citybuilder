import { IslandOfferCard, WorldBackdrop } from "@citybuilder/ui";

const OnMap = ({ children, h = 440 }: { children: React.ReactNode; h?: number }) => (
  <WorldBackdrop width={460} height={h} zoom={2}>
    <div style={{ padding: 16 }}>{children}</div>
  </WorldBackdrop>
);

const forest = { title: "Old forest", why: "Felled trees grow back by themselves. Lumberjacks here need no foresters." };
const waldAlt = { title: "Alter Wald", why: "Gefällte Bäume wachsen von selbst nach. Holzfäller brauchen hier keine Förster." };
const promise = "Until they land you can call them back. You get everything back.";
const versprechen = "Bis zur Landung kannst du sie zurückrufen. Dann bekommst du alles zurück.";

export const StillSaving = () => (
  <OnMap>
    <IslandOfferCard
      title="Kelpwall"
      caption="Nobody lives here yet"
      forest={forest}
      rows={[["Settlers, a ship, 40 wood and 20 planks", "$10,000"]]}
      missing={{ fill: 0.51, label: "$5,360 more and they can sail", reserve: "The island costs $10,000. $1,000 always stays in your till." }}
    />
  </OnMap>
);

export const StillSavingGerman = () => (
  <OnMap>
    <IslandOfferCard
      title="Kelpwall"
      caption="Hier wohnt noch niemand"
      forest={waldAlt}
      rows={[["Siedler, ein Schiff, 40 Holz und 20 Bretter", "$10.000"]]}
      missing={{ fill: 0.51, label: "Noch $5.360, dann segeln sie los", reserve: "Die Insel kostet $10.000. $1.000 bleiben immer in deiner Kasse." }}
      closeLabel="Schließen"
    />
  </OnMap>
);

export const ReadyToSail = () => (
  <OnMap>
    <IslandOfferCard
      title="Kelpwall"
      caption="Nobody lives here yet"
      forest={forest}
      rows={[
        ["Settlers, a ship, 40 wood and 20 planks", "$10,000"],
        ["Stays in your till", "$1,640"],
      ]}
      action="Send settlers · $10,000"
      promise={promise}
    />
  </OnMap>
);

export const ReadyToSailGerman = () => (
  <OnMap>
    <IslandOfferCard
      title="Kelpwall"
      caption="Hier wohnt noch niemand"
      forest={waldAlt}
      rows={[
        ["Siedler, ein Schiff, 40 Holz und 20 Bretter", "$10.000"],
        ["Bleibt in deiner Kasse", "$1.640"],
      ]}
      action="Siedler schicken · $10.000"
      promise={versprechen}
      closeLabel="Schließen"
    />
  </OnMap>
);

export const TooEarly = () => (
  <OnMap h={180}>
    <IslandOfferCard title="Thornholm" caption="Nobody lives here yet" text="Kelpwall comes first" />
  </OnMap>
);

export const TooEarlyGerman = () => (
  <OnMap h={180}>
    <IslandOfferCard title="Thornholm" caption="Hier wohnt noch niemand" text="Zuerst kommt Kelpwall" closeLabel="Schließen" />
  </OnMap>
);

export const UnderWay = () => (
  <OnMap h={240}>
    <IslandOfferCard
      title="Settlers sail to Kelpwall"
      text="They land in about 35 seconds. If you call them back, your $10,000 comes back too."
      action="Follow ship"
      secondAction="Call back"
    />
  </OnMap>
);

export const UnderWayGerman = () => (
  <OnMap h={260}>
    <IslandOfferCard
      title="Siedler segeln nach Kelpwall"
      text="Sie landen in etwa 35 Sekunden. Rufst du sie zurück, bekommst du auch deine $10.000 zurück."
      action="Schiff folgen"
      secondAction="Zurückrufen"
      closeLabel="Schließen"
    />
  </OnMap>
);

export const CalledBack = () => (
  <OnMap h={220}>
    <IslandOfferCard title="Your settlers are back" text="$10,000 is in your till again. Kelpwall can wait." action="Good" closable={false} />
  </OnMap>
);

export const CalledBackGerman = () => (
  <OnMap h={220}>
    <IslandOfferCard title="Deine Siedler sind zurück" text="$10.000 sind wieder in deiner Kasse. Kelpwall kann warten." action="Gut" closable={false} />
  </OnMap>
);
