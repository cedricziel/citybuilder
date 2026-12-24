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
