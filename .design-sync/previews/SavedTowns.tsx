import { SavedTowns } from "@citybuilder/ui";

export const Towns = () => (
  <SavedTowns
    width={390}
    height={720}
    towns={[
      { title: "Greenhold", detail: "Medieval · 1206 · 184 residents", played: "Played 2 hours ago", picture: "house" },
      { title: "Saltmere", detail: "Antiquity · 492 BC · 61 residents", played: "Played yesterday", picture: "vineyard" },
      { title: "The Guild Charter", campaign: true, subtitle: "The Long Chronicle · Chapter 3", detail: "1208 · 96 residents · 2 of 4 goals", played: "Played December 18", picture: "house" },
      { title: "The Guild Town", campaign: true, subtitle: "Scenario", result: "won", detail: "1211 · 140 residents", played: "Played December 2", picture: "house" },
    ]}
  />
);

export const ClosedTowns = () => (
  <SavedTowns
    width={390}
    height={560}
    towns={[
      { title: "Saltmere", detail: "Antiquity · 492 BC · 61 residents", needsUpdate: true, picture: "vineyard" },
      { title: "Nov 20, 2026 at 7:02 PM", unreadable: true },
      { title: "The Guild Charter", campaign: true, subtitle: "The Long Chronicle · Chapter 3", result: "lost", detail: "1210 · 88 residents", played: "Played December 18", picture: "house" },
    ]}
  />
);

export const Loading = () => (
  <SavedTowns
    width={390}
    height={300}
    towns={[
      { title: "Greenhold", detail: "Medieval · 1206 · 184 residents", played: "Played 2 hours ago", picture: "house" },
      { title: "Dec 18, 2026 at 9:14 PM", played: "Played December 18", loading: true },
    ]}
  />
);

const renameTowns = [
  { title: "Oberschwarzbach-am-Stein", detail: "Medieval · 1206 · 184 residents", played: "Played 2 hours ago", picture: "house" as const },
  { title: "Saltmere", detail: "Antiquity · 492 BC · 61 residents", played: "Played yesterday", picture: "vineyard" as const },
];

export const LongName = () => <SavedTowns width={375} height={400} towns={renameTowns} />;

export const Rename = () => <SavedTowns width={375} height={400} towns={renameTowns} rename={{ name: "Saltmere", original: "Saltmere" }} />;

export const RenameEmptied = () => <SavedTowns width={375} height={400} towns={renameTowns} rename={{ name: "", original: "Saltmere" }} />;

export const NarrowWithResults = () => (
  <SavedTowns
    width={320}
    height={440}
    towns={[
      { title: "Flaxmere", detail: "Medieval · 1205 · 25 residents", played: "Played 6 days ago", picture: "house" },
      { title: "The First Harvest", campaign: true, subtitle: "Scenario", result: "won", detail: "492 BC · 0 residents", played: "Played 6 days ago", picture: "vineyard" },
    ]}
  />
);

export const ConfirmDelete = () => <SavedTowns width={375} height={480} towns={renameTowns} confirmDelete={{ name: "Saltmere" }} />;

export const ConfirmDeleteLongName = () => (
  <SavedTowns width={375} height={480} towns={renameTowns} confirmDelete={{ name: "Oberschwarzbach-am-Stein" }} />
);

export const DeleteFailed = () => <SavedTowns width={375} height={480} towns={renameTowns} deleteFailed={{ name: "Saltmere" }} />;
