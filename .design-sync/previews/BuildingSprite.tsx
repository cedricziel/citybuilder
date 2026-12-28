import { BuildingSprite, buildingFootprint, type BuildingArt } from "@citybuilder/ui";

const Cell = ({ art, night }: { art: BuildingArt; night?: boolean }) => {
  const [w, h] = buildingFootprint(art);
  return (
    <div style={{ display: "flex", flexDirection: "column", alignItems: "center", gap: 4 }}>
      <BuildingSprite building={art} night={night} />
      <span className="cb-caption2 cb-mono cb-secondary">
        {art} · {w}×{h}
      </span>
    </div>
  );
};

const Row = ({ list, night }: { list: BuildingArt[]; night?: boolean }) => (
  <div style={{ display: "flex", flexWrap: "wrap", alignItems: "flex-end", gap: 16, maxWidth: 820 }}>
    {list.map((art) => (
      <Cell key={art} art={art} night={night} />
    ))}
  </div>
);

export const Housing = () => <Row list={["house", "house-tier2", "house-tier3"]} />;

/** The three looks a house can have; the game picks one by where the house stands. */
export const HouseLooks = () => (
  <div style={{ display: "flex", alignItems: "flex-end", gap: 16 }}>
    {([0, 1, 2] as const).map((look) => (
      <BuildingSprite key={look} building="house" look={look} />
    ))}
  </div>
);

export const Production = () => (
  <Row list={["lumberjack-hut", "forester", "sawmill", "farm", "grain-farm", "windmill", "quern-house", "bakery", "mine", "charcoal-burner", "smelter", "toolsmith", "sheep-farm", "weaver"]} />
);

export const Culture = () => (
  <Row list={["hop-garden", "brewery", "mead-hall", "vineyard", "winery", "forum", "tea-garden", "tea-house", "temple-garden", "coffee-grove", "roastery", "caravanserai"]} />
);

export const Civic = () => <Row list={["town-center", "warehouse", "library", "guild-hall", "gallery", "monument"]} />;

export const Waterfront = () => <Row list={["port-n", "port-e", "shipyard-n", "shipyard-e"]} />;

export const Industry = () => <Row list={["steam-engine", "power-plant"]} />;

/** Seasonal events: the fire watch, the granary, the physician and herb garden, and the ruins a fire leaves on each footprint. */
export const Events = () => (
  <Row list={["fire-watch", "granary", "physician", "herb-garden", "ruins-1x1", "ruins", "ruins-3x3"]} />
);

export const Night = () => (
  <div className="cb-theme-dark" style={{ background: "#1b2440", padding: 16, borderRadius: 8 }}>
    <Row list={["house", "house-tier2", "house-tier3", "bakery", "windmill", "toolsmith", "weaver", "fire-watch"]} night />
  </div>
);

/** Winter: the snow lies over each sprite; at night it takes the tint and the windows light above it. The road freezes. */
export const Winter = () => (
  <div style={{ display: "flex", alignItems: "flex-end", gap: 16 }}>
    {(["house", "bakery", "temple-garden", "town-center"] as const).map((art) => (
      <BuildingSprite key={art} building={art} winter />
    ))}
    <BuildingSprite building="house" winter night />
    <BuildingSprite building="road" winter />
  </div>
);
