import { NextGoalCard, WorldBackdrop, defaultMerchantRows, type NextGoalRow } from "@citybuilder/ui";

const OnMap = ({ children, h = 440 }: { children: React.ReactNode; h?: number }) => (
  <WorldBackdrop width={460} height={h} zoom={2}>
    <div style={{ position: "absolute", top: 16, right: 16 }}>{children}</div>
  </WorldBackdrop>
);

const sub = "They pay twice the tax of citizens. A full house moves up once your town has all of this.";
const subDE = "Sie zahlen doppelt so viel Steuern wie Bürger. Ein volles Haus steigt auf, sobald deine Stadt all das hat.";

const rowsDE: NextGoalRow[] = [
  { title: "Nahrung das ganze Jahr", reason: "Ein Hof ernährt etwa 5 Leute, im Winter 2 bis 3." },
  { title: "Backe Brot", reason: "Getreidehof, Handmühle und Bäckerei." },
  { title: "Webe Tuch", reason: "Erforsche Webkunst, dann Schäferei und Weberei." },
  { title: "Braue Bier", met: true },
  { title: "Stelle Werkzeug her", reason: "Erforsche Bergbau und Metallkunde. Dann Bergwerk, Köhlerei, Schmelzhütte und Schmiede." },
];

export const Open = () => (
  <OnMap>
    <NextGoalCard subtitle={sub} />
  </OnMap>
);

export const OpenGerman = () => (
  <OnMap>
    <NextGoalCard title="Nächstes Ziel: Kaufleute" name="Kaufleute" subtitle={subDE} rows={rowsDE} />
  </OnMap>
);

export const AllTicked = () => (
  <OnMap h={400}>
    <NextGoalCard subtitle="Everything is there. A full house moves up soon." rows={defaultMerchantRows.map((row) => ({ ...row, met: true }))} />
  </OnMap>
);

export const AllTickedGerman = () => (
  <OnMap h={400}>
    <NextGoalCard
      title="Nächstes Ziel: Kaufleute"
      name="Kaufleute"
      subtitle="Alles ist da. Bald steigt ein volles Haus auf."
      rows={rowsDE.map((row) => ({ ...row, met: true }))}
    />
  </OnMap>
);

export const NextAge = () => (
  <OnMap h={200}>
    <NextGoalCard
      title="Next goal: The Renaissance"
      name="Renaissance"
      rows={[{ title: "20 merchants: you have 12" }, { title: "Research Printing Press" }]}
    />
  </OnMap>
);

export const NextAgeGerman = () => (
  <OnMap h={200}>
    <NextGoalCard
      title="Nächstes Ziel: die Renaissance"
      name="Renaissance"
      rows={[{ title: "20 Kaufleute: du hast 12" }, { title: "Erforsche: Buchdruck" }]}
    />
  </OnMap>
);

export const CollapsedCapsule = () => (
  <OnMap h={80}>
    <NextGoalCard collapsed />
  </OnMap>
);
