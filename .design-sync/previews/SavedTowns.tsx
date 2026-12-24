import { SavedTowns } from "@citybuilder/ui";

export const Towns = () => (
  <SavedTowns
    width={390}
    height={640}
    towns={[
      { title: "Medieval · 1206", detail: "184 residents", played: "Played 2 hours ago", picture: "house" },
      { title: "Antiquity · 492 BC", detail: "61 residents", played: "Played yesterday", picture: "vineyard" },
      { title: "The Guild Charter", detail: "1208 · 96 residents", played: "Played December 18", picture: "house" },
      { title: "Industrial · 1794", detail: "312 residents", played: "Played December 3", picture: "smelter" },
      { title: "Nov 20, 2026 at 7:02 PM", unreadable: true },
    ]}
  />
);

export const Loading = () => (
  <SavedTowns
    width={390}
    height={300}
    towns={[
      { title: "Medieval · 1206", detail: "184 residents", played: "Played 2 hours ago", picture: "house" },
      { title: "Dec 18, 2026 at 9:14 PM", played: "Played December 18", loading: true },
    ]}
  />
);
