import { OrdersBoard, WorldBackdrop, type OrderCard } from "@citybuilder/ui";

const crownTimber: OrderCard = {
  id: 1,
  issuer: "The Crown",
  colour: "player",
  title: "Timber for the fleet",
  good: "planks",
  goodName: "planks",
  quantity: 54,
  deadline: "by Autumn 1203",
  reward: "$540",
  favour: "+2 favour",
  missNote: "If missed: favour −2",
  accepted: true,
  progress: 38 / 54,
  status: "In stores 38 of 54",
  canSend: false,
  canAbandon: true,
};

const planBread = 'Plan a route under "Ships & islands": load bread in your port, unload it in Ravenmoor.';
const breadRoom = {
  offerStatus: "With your own ship to Ravenmoor. Offer ends with spring",
  note: `${planBread} All your ships are busy. A shipyard builds another.`,
};

const ravenmoorBread: OrderCard = {
  id: 2,
  issuer: "Ravenmoor",
  colour: "crimson",
  title: "Bread for Ravenmoor",
  good: "bread",
  goodName: "bread",
  quantity: 24,
  deadline: "by Summer 1203",
  reward: "$120",
  favour: "+2 favour",
  missNote: "If missed: favour −2",
  accepted: true,
  byShip: true,
  progress: 8 / 24,
  status: "Delivered 8 of 24 by ship",
  shipNote: planBread,
  plansRoute: true,
  shipRoom: breadRoom,
};

const crownTools: OrderCard = {
  id: 3,
  issuer: "The Crown",
  colour: "player",
  title: "Tools for the works",
  good: "tools",
  goodName: "tools",
  quantity: 12,
  deadline: "by Winter 1203",
  reward: "$486",
  favour: "+2 favour",
  missNote: "If missed: favour −2",
  status: "Offer ends with spring",
  canAccept: false,
};

const favour = [
  { name: "The Crown", colour: "player" as const, value: 7 },
  { name: "Ravenmoor", colour: "crimson" as const, value: 3 },
  { name: "Saltmere", colour: "azure" as const, value: 0 },
];

const OnMap = ({ children }: { children: React.ReactNode }) => (
  <WorldBackdrop width={420} height={560} zoom={2}>
    <div style={{ padding: 16, display: "flex", justifyContent: "flex-end" }}>{children}</div>
  </WorldBackdrop>
);

export const AtTheLimit = () => (
  <OnMap>
    <OrdersBoard cards={[crownTimber, ravenmoorBread, crownTools]} favour={favour} height={520} />
  </OnMap>
);

export const OfferWaiting = () => (
  <OnMap>
    <OrdersBoard
      cards={[
        { ...crownTools, canAccept: true },
        {
          ...ravenmoorBread,
          accepted: false,
          progress: undefined,
          status: breadRoom.offerStatus,
          canAccept: true,
        },
      ]}
      favour={favour}
      height={420}
    />
  </OnMap>
);

const festivalBread: OrderCard = {
  id: 4,
  issuer: "Your town",
  colour: "player",
  title: "Bread for the festival",
  good: "bread",
  goodName: "bread",
  quantity: 12,
  deadline: "by Spring 1204",
  reward: "Festival",
  favour: "No favour at stake",
  festival: true,
  status: "Offer ends with spring",
  canAccept: true,
};

const festivalBeer: OrderCard = {
  ...festivalBread,
  id: 5,
  title: "Beer for the festival",
  good: "beer",
  goodName: "beer",
  quantity: 8,
};

export const FestivalBesideTheLimit = () => (
  <OnMap>
    <OrdersBoard cards={[crownTimber, ravenmoorBread, festivalBread, festivalBeer]} favour={favour} height={528} />
  </OnMap>
);

export const CardsKeepTheirPlaces = () => (
  <OnMap>
    <OrdersBoard
      cards={[
        { ...crownTimber, closed: "Missed. Favour −2.", favourGone: true, canAbandon: false },
        { ...crownTools, closed: "This offer has ended." },
        { ...crownTools, id: 6, canAccept: true },
      ]}
      favour={favour}
      height={520}
    />
  </OnMap>
);

export const TownWaits = () => (
  <OnMap>
    <OrdersBoard
      cards={[{ ...crownTools, canAccept: true }]}
      favour={favour}
      height={420}
      waitNote="The town waits while an offer is open. Accept it, decline it or close the board."
    />
  </OnMap>
);

export const EmptyInAnOldTown = () => (
  <OnMap>
    <OrdersBoard
      cards={[]}
      favour={favour}
      height={240}
      emptyText="No orders right now. The Crown may ask in Spring 1204; neighbours ask when they are short."
    />
  </OnMap>
);

const neighbourOffer: OrderCard = {
  ...ravenmoorBread,
  accepted: false,
  progress: undefined,
  status: breadRoom.offerStatus,
  canAccept: true,
};

/** An iPhone SE in landscape, the minimap hidden. */
const OnPhone = ({ children }: { children: React.ReactNode }) => (
  <WorldBackdrop width={667} height={375} zoom={2}>
    <div style={{ padding: "60px 8px 8px", display: "flex", justifyContent: "flex-end" }}>{children}</div>
  </WorldBackdrop>
);

export const PhoneLandscape = () => (
  <OnPhone>
    <OrdersBoard cards={[neighbourOffer, { ...crownTools, canAccept: true }]} favour={favour} width={300} height={307} compact />
  </OnPhone>
);

export const PhoneLandscapeToolArmed = () => (
  <OnPhone>
    <OrdersBoard cards={[neighbourOffer, { ...crownTools, canAccept: true }]} favour={favour} width={300} height={191} compact />
  </OnPhone>
);

export const PhoneLandscapeAccepted = () => (
  <OnPhone>
    <OrdersBoard cards={[crownTimber, ravenmoorBread]} favour={favour} width={300} height={307} compact />
  </OnPhone>
);

const planFood = "Plane eine Route unter „Schiffe & Inseln“: Nahrung in deinem Hafen laden, in Tidenmoor entladen.";
const foodRoom = {
  offerStatus: "Mit deinem eigenen Schiff nach Tidenmoor. Angebot gilt bis Ende Sommer",
  note: `${planFood} Alle deine Schiffe sind unterwegs. Eine Werft baut ein weiteres.`,
};
const food: OrderCard = {
  ...ravenmoorBread,
  issuer: "Tidenmoor",
  title: "Nahrung für die Nachbarn",
  good: "food",
  goodName: "Nahrung",
  quantity: 50,
  deadline: "bis Herbst 1205",
  reward: "$80",
  favour: "+2 Gunst",
  status: "0 von 50 per Schiff geliefert",
  progress: 0,
  canAbandon: true,
  shipRoom: foodRoom,
};

/** The three lines of an accepted order by ship, as the German game words them. */
export const ShipNotesGerman = () => (
  <WorldBackdrop width={420} height={720} zoom={2}>
    <div style={{ padding: 16, display: "flex", justifyContent: "flex-end" }}>
      <OrdersBoard
        cards={[
          { ...food, shipNote: planFood, plansRoute: true },
          { ...food, id: 7, shipNote: `${planFood} Dein Schiff ist unterwegs. Eine Werft baut ein weiteres.`, plansRoute: true },
          { ...food, id: 8, shipNote: "Deine Route bringt Nahrung nach Tidenmoor.", progress: 0.4, status: "20 von 50 per Schiff geliefert" },
        ]}
        favour={favour}
        favourNote="Gunst bei der Krone macht Forschung günstiger, bei Nachbarn bringt sie bessere Preise."
        height={680}
      />
    </div>
  </WorldBackdrop>
);
