import { SailingNote, WorldBackdrop } from "@citybuilder/ui";

const OnMap = ({ children, h = 210 }: { children: React.ReactNode; h?: number }) => (
  <WorldBackdrop width={460} height={h} zoom={2}>
    <div style={{ padding: 16 }}>{children}</div>
  </WorldBackdrop>
);

export const AHouseAsks = () => (
  <OnMap>
    <SailingNote
      kind="question"
      title="A family wants to move up"
      text="They would become merchants, but there is no beer. Hops don't grow here, but they do on Kelpwall, another island of yours."
      action="Show me Kelpwall"
    />
  </OnMap>
);

export const ThanksToYourShip = () => (
  <OnMap h={180}>
    <SailingNote
      kind="thanks"
      title="Merchants, thanks to your ship"
      text="The first beer from Kelpwall's hops is here. A family has moved up."
      action="Go to the house"
    />
  </OnMap>
);

export const StillAtAnchor = () => (
  <OnMap h={180}>
    <SailingNote
      kind="idle"
      title="Your ship is still at anchor"
      text="Goods wait on Kelpwall: 40 wood, 20 planks."
      action="Ships & islands"
    />
  </OnMap>
);
