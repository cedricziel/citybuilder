import { BuildTray, WorldBackdrop, decorDrawerTiles, decorTilesFor, germanDecorDrawerTiles, newTownTrayTiles, trayTileWidth } from "@citybuilder/ui";

// A 402pt phone's tray over the dock.
const OnPhone = ({ children }: { children: React.ReactNode }) => (
  <WorldBackdrop width={402} height={160} zoom={1.5}>
    <div style={{ position: "absolute", left: 8, right: 8, bottom: 8 }}>{children}</div>
  </WorldBackdrop>
);

export const AllBuildings = () => (
  <OnPhone>
    <BuildTray tileWidth={trayTileWidth(402)} tiles={newTownTrayTiles} />
  </OnPhone>
);

export const Armed = () => (
  <OnPhone>
    <BuildTray tileWidth={trayTileWidth(402)} tiles={newTownTrayTiles} armed="House" />
  </OnPhone>
);

export const MissingGoodsAndMoney = () => (
  <OnPhone>
    <BuildTray tileWidth={trayTileWidth(402)} tiles={newTownTrayTiles.map((tile) => (tile.label === "Granary" ? { ...tile, unaffordable: true } : tile))} />
  </OnPhone>
);

export const Locked = () => (
  <OnPhone>
    <BuildTray tileWidth={trayTileWidth(402)} tiles={newTownTrayTiles} leading="Library" />
  </OnPhone>
);

// An island game at home: the hop garden names the island it grows on.
export const GrowsElsewhere = () => (
  <OnPhone>
    <BuildTray
      tileWidth={trayTileWidth(402)}
      tiles={[
        ...newTownTrayTiles.filter((tile) => tile.category === "Gather" && !tile.needs),
        { category: "Gather", label: "Hop Garden", art: "hop-garden", cost: 60, makes: "hops", growsOn: "Kelpwall" },
      ]}
    />
  </OnPhone>
);

export const Landscape = () => (
  <WorldBackdrop width={460} height={340} zoom={1.5}>
    <div style={{ position: "absolute", left: 16, top: 16, bottom: 16, display: "flex" }}>
      <BuildTray tiles={newTownTrayTiles} armed="House" orientation="column" />
    </div>
  </WorldBackdrop>
);

export const Decor = () => (
  <OnPhone>
    <BuildTray tileWidth={trayTileWidth(402)} tiles={decorDrawerTiles.map((tile) => ({ ...tile, category: "Decor" as const }))} armed="Tree" />
  </OnPhone>
);

export const DecorGerman = () => (
  <OnPhone>
    <BuildTray tileWidth={trayTileWidth(402)} tiles={germanDecorDrawerTiles.map((tile) => ({ ...tile, category: "Decor" as const }))} armed="Baum" />
  </OnPhone>
);

export const DecorEastAsian = () => (
  <OnPhone>
    <BuildTray tileWidth={trayTileWidth(402)} tiles={decorTilesFor("east-asian").map((tile) => ({ ...tile, category: "Decor" as const }))} armed="Tree" />
  </OnPhone>
);
