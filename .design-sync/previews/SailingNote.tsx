import { SailingNote, WorldBackdrop } from "@citybuilder/ui";

const OnMap = ({ children, h = 240 }: { children: React.ReactNode; h?: number }) => (
  <WorldBackdrop width={460} height={h} zoom={2}>
    <div style={{ padding: 16 }}>{children}</div>
  </WorldBackdrop>
);

export const AHouseAsks = () => (
  <OnMap>
    <SailingNote
      kind="question"
      title="Your first citizens want beer"
      text="With beer they pay more tax, and later they can move up. Hops don't grow here, but they do on Kelpwall, another island of yours."
      action="Show me Kelpwall"
    />
  </OnMap>
);

export const ThanksToYourShip = () => (
  <OnMap h={220}>
    <SailingNote
      kind="thanks"
      title="Beer, thanks to your ship"
      text="The first beer from Kelpwall's hops is here. This family now pays more tax."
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

export const ARouteNeedsAShip = () => (
  <OnMap h={180}>
    <SailingNote
      kind="needsShip"
      title="Route needs a ship"
      text="It carries nothing until a ship sails it."
      action="Ships & islands"
    />
  </OnMap>
);

export const AFamilyMovedBackDown = () => (
  <OnMap>
    <SailingNote
      kind="lostLuxury"
      title="A family moved back down"
      text="There is no beer left. A ship can bring hops from Kelpwall."
      action="Show me Kelpwall"
    />
  </OnMap>
);

export const BreadRanOut = () => (
  <OnMap>
    <SailingNote
      kind="lostGood"
      title="A family moved back down"
      text="There is no bread left. Build a bakery, and check that it gets flour."
      action="Build a bakery"
    />
  </OnMap>
);

export const ToolsRanOutGerman = () => (
  <OnMap h={200}>
    <SailingNote
      kind="lostGood"
      title="Eine Familie ist abgestiegen"
      text="Es gibt kein Werkzeug mehr. Baue eine Schmiede und prüfe, ob sie Eisen und Bretter bekommt."
    />
  </OnMap>
);

export const WinterIsComing = () => (
  <OnMap>
    <SailingNote
      kind="winter"
      title="Winter is coming"
      text="Farms give half as much in winter. Your 3 farms will feed about 7 people, and you have 18. Build more farms, or buy food now."
      action="Build a farm"
    />
  </OnMap>
);

export const WinterIsComingGerman = () => (
  <OnMap>
    <SailingNote
      kind="winter"
      title="Der Winter kommt"
      text="Im Winter geben Höfe nur die Hälfte. Deine 3 Höfe ernähren dann etwa 7 Leute, du hast 18. Baue mehr Höfe oder kaufe jetzt Nahrung."
      action="Hof bauen"
    />
  </OnMap>
);

export const PeopleLeaveHungry = () => (
  <OnMap>
    <SailingNote
      kind="hunger"
      title="People are leaving hungry"
      text="A house has run out of food, so people move away. Farms give half as much in winter, and bread doesn't replace food. Build more farms, or buy food."
      action="Show me"
    />
  </OnMap>
);

export const ABuildingStandsIdle = () => (
  <OnMap h={200}>
    <SailingNote kind="idleBuilding" art="farm" title="Farm stands idle" text="Without a road, its food never reaches the town." action="Show me" />
  </OnMap>
);

export const ABuildingStandsIdleGerman = () => (
  <OnMap h={200}>
    <SailingNote kind="idleBuilding" art="farm" title="Hof steht still" text="Ohne Straße kommt seine Nahrung nie in der Stadt an." action="Zeig es mir" />
  </OnMap>
);

export const TheSettlersLanded = () => (
  <OnMap>
    <SailingNote kind="landed" title="Your settlers have landed" text="They are building a town center on Stillwick." action="Watch" />
  </OnMap>
);

export const TheSettlersLandedGerman = () => (
  <OnMap>
    <SailingNote
      kind="landed"
      title="Deine Siedler sind gelandet"
      text="Sie bauen auf Grünwald ein Rathaus."
      action="Ansehen"
      dismissLabel="Nicht jetzt"
    />
  </OnMap>
);

export const TheIslandIsYours = () => (
  <OnMap>
    <SailingNote
      kind="yours"
      title="Stillwick is yours"
      text="40 wood and 20 planks are in the new town center. The ship stays with you, too."
      action="Build a port"
    />
  </OnMap>
);

export const TheIslandIsYoursGerman = () => (
  <OnMap>
    <SailingNote
      kind="yours"
      title="Grünwald gehört dir"
      text="Im neuen Rathaus liegen 40 Holz und 20 Bretter. Auch das Schiff bleibt bei dir."
      action="Hafen bauen"
      dismissLabel="Später"
    />
  </OnMap>
);
