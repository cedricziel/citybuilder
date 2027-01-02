import { BuildDrawer, WorldBackdrop, decorDrawerTiles, decorTilesFor, gatherDrawerTiles, germanDecorDrawerTiles } from "@citybuilder/ui";

const OnMap = ({ children }: { children: React.ReactNode }) => (
  <WorldBackdrop width={460} height={390} zoom={2}>
    <div style={{ position: "absolute", left: 16, top: 16 }}>{children}</div>
  </WorldBackdrop>
);

export const Gather = () => (
  <OnMap>
    <BuildDrawer category="Gather" tiles={gatherDrawerTiles} />
  </OnMap>
);

export const ArmedLumberjack = () => (
  <OnMap>
    <BuildDrawer category="Gather" tiles={gatherDrawerTiles} armed="Lumberjack" />
  </OnMap>
);

export const Craft = () => (
  <OnMap>
    <BuildDrawer
      category="Craft"
      tiles={[
        { label: "Sawmill", art: "sawmill", cost: 120 },
        { label: "Bakery", art: "bakery", cost: 90 },
        { label: "Quern House", art: "quern-house", cost: 60 },
        { label: "Windmill", art: "windmill", cost: 110, needs: "Milling" },
        { label: "Charcoal", art: "charcoal-burner", cost: 70, needs: "Mining" },
        { label: "Smelter", art: "smelter", cost: 150, needs: "Metallurgy" },
        { label: "Weaver", art: "weaver", cost: 120, needs: "Weaving" },
      ]}
    />
  </OnMap>
);

export const Decor = () => (
  <OnMap>
    <BuildDrawer category="Decor" tiles={decorDrawerTiles} columns={4} armed="Tree" />
  </OnMap>
);

export const DecorGerman = () => (
  <OnMap>
    <BuildDrawer category="Deko" tiles={germanDecorDrawerTiles} columns={4} />
  </OnMap>
);

export const DecorMediterranean = () => (
  <OnMap>
    <BuildDrawer category="Decor" tiles={decorTilesFor("mediterranean")} columns={4} />
  </OnMap>
);

export const DecorEastAsian = () => (
  <OnMap>
    <BuildDrawer category="Decor" tiles={decorTilesFor("east-asian")} columns={4} />
  </OnMap>
);

export const DecorMiddleEastern = () => (
  <OnMap>
    <BuildDrawer category="Decor" tiles={decorTilesFor("middle-eastern")} columns={4} />
  </OnMap>
);
