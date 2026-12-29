import { Button } from "../Button/Button";
import { Glass } from "../Glass/Glass";
import { GoodIcon, type Good } from "../GoodIcon/GoodIcon";
import { Icon } from "../Icon/Icon";
import { ownerColours, type MinimapOwner } from "../Minimap/Minimap";
import "./OrdersBoard.css";

export interface OrderCard {
  id: number;
  /** "The Crown" or a rival town's name: "Ravenmoor". */
  issuer: string;
  /** Picks the issuer's dot: the crown's gold (`player`) or a rival's colour. */
  colour: MinimapOwner;
  /** "Timber for the fleet". */
  title: string;
  good: Good;
  /** "planks". */
  goodName: string;
  quantity: number;
  /** "by Autumn 1203". */
  deadline: string;
  /** "$540". */
  reward: string;
  /** "+2 favour". */
  favour: string;
  /** "If missed: favour −2", on a line of its own; none for the town's festival orders. */
  missNote?: string;
  /** Accepted orders are outlined in the accent and show progress. */
  accepted?: boolean;
  /** A rival's order, filled by ship at its port. */
  byShip?: boolean;
  /**
   * One of the town's two festival orders: a party popper instead of the
   * issuer's dot, a warm card, "Festival" for the reward and no favour.
   * Accepting it never counts toward the limit of two.
   */
  festival?: boolean;
  /** 0...1 of the quantity in the stores or delivered; accepted orders only. */
  progress?: number;
  /**
   * "In stores 38 of 54", "Delivered 8 of 24 by ship", "Offer ends with spring" or, from a neighbour,
   * "With your own ship to Ravenmoor. Offer ends with spring".
   */
  status: string;
  /**
   * What an accepted order by ship says to do: how to plan its route, that no ship is free for it,
   * or "Your route brings bread to Ravenmoor."
   */
  shipNote?: string;
  /** The ship note asks for a route: it reads as a link and leads to planning one. */
  plansRoute?: boolean;
  /**
   * The offer's status and the longest ship note of an order by ship. The card keeps their room in
   * every state, so accepting it moves no card below. The compact card keeps none.
   */
  shipRoom?: { offerStatus: string; note: string };
  canAccept?: boolean;
  canSend?: boolean;
  canAbandon?: boolean;
  /**
   * The order is over: "This offer has ended.", "Declined", "Missed. Favour −2.",
   * "Abandoned. Favour −2." or "Filled". The card fades, keeps its height and shows
   * the note where its status and buttons were.
   */
  closed?: string;
  /** Missed or given up: the favour to win is hidden, its space kept. */
  favourGone?: boolean;
}

export interface FavourRow {
  name: string;
  colour: MinimapOwner;
  value: number;
}

export interface OrdersBoardProps {
  cards: OrderCard[];
  /** The favour of the crown and of each rival, as pills under the title. */
  favour: FavourRow[];
  /** What favour is for, under the pills; a town without neighbours names the crown only. */
  favourNote?: string;
  /**
   * What a board without cards says: "No orders yet. …" in the first year, later the season
   * in which the crown may next ask.
   */
  emptyText?: string;
  /** Below the cards while the town waits for an answer to an offer. */
  waitNote?: string;
  /** 340 on iPad and Mac, 300 on a phone, 520 on Apple TV. Default 340. */
  width?: number;
  height?: number;
  /**
   * The form for a phone in landscape, where the screen is short: no order titles, a ferry
   * beside a neighbour's name, Accept and Decline side by side and each half the card wide,
   * the offers counted beside "Orders" and the favour pills below the cards.
   */
  compact?: boolean;
  onClose?: () => void;
}

/**
 * While the board is open every card keeps its place: one that ends stays as
 * a closed card, and new offers go below. A newly opened board starts with the
 * orders missed in the last season.
 *
 * The order board: a glass column on the trailing edge, below the menu
 * buttons and above the minimap, never covering the minimap or the build
 * rail. Accepted orders first, then offers by deadline, each a card with the
 * issuer, good, reward and the buttons its state allows. On a phone in
 * portrait it is a sheet instead, and on a phone in landscape it takes the
 * `compact` form.
 */
export function OrdersBoard({
  cards,
  favour,
  favourNote = "Favour with the Crown makes research cheaper, with neighbours it gets you better prices.",
  emptyText,
  waitNote,
  width = 340,
  height,
  compact,
  onClose,
}: OrdersBoardProps) {
  const offers = cards.filter((card) => !card.accepted && !card.closed).length;
  const pills = (
    <div className="cb-orders__favour">
      <div className="cb-orders__pills" aria-label="Favour">
        {favour.map((row) => (
          <span key={row.name} className="cb-orders__pill">
            <span className="cb-orders__dot" style={{ background: ownerColours[row.colour] }} />
            <span className="cb-caption">{row.name.replace("The ", "")}</span>
            <span className="cb-caption cb-mono cb-semibold">{row.value}</span>
          </span>
        ))}
      </div>
      <span className="cb-caption2 cb-secondary">{favourNote}</span>
    </div>
  );
  return (
    <Glass
      radius={12}
      padding={compact ? "12px" : "14px"}
      className={compact ? "cb-orders cb-orders--compact" : "cb-orders"}
      style={{ width, height }}
    >
      <div className="cb-orders__head">
        <span className="cb-title3 cb-bold">Orders</span>
        {compact && offers > 0 ? (
          <span className="cb-caption cb-secondary">{offers === 1 ? "1 offer" : `${offers} offers`}</span>
        ) : null}
        <span className="cb-orders__grow" />
        <button type="button" className="cb-orders__close" aria-label="Close orders" onClick={onClose}>
          <Icon name="xmark" size={14} />
        </button>
      </div>
      {compact ? null : pills}
      <div className="cb-orders__scroll">
        {cards.length === 0 && emptyText ? <span className="cb-caption cb-secondary">{emptyText}</span> : null}
        {cards.map((card) =>
          compact ? <CompactOrderCardView key={card.id} card={card} /> : <OrderCardView key={card.id} card={card} />,
        )}
        {waitNote ? (
          <span className="cb-orders__wait cb-caption cb-secondary">
            <Icon name="pause.circle" size={14} />
            <span>{waitNote}</span>
          </span>
        ) : null}
        {compact ? pills : null}
      </div>
    </Glass>
  );
}

function cardClass(card: OrderCard) {
  return [
    "cb-orders__card",
    card.closed && "cb-orders__card--closed",
    !card.closed && card.accepted && "cb-orders__card--accepted",
    !card.closed && card.festival && "cb-orders__card--festival",
  ]
    .filter(Boolean)
    .join(" ");
}

function IssuerMark({ card }: { card: OrderCard }) {
  return card.festival ? (
    <Icon name="party.popper.fill" size={12} color="var(--cb-festival)" />
  ) : (
    <span className="cb-orders__dot" style={{ background: ownerColours[card.colour] }} />
  );
}

function Progress({ card }: { card: OrderCard }) {
  return (
    <div className="cb-orders__progress" role="progressbar" aria-valuenow={Math.round((card.progress ?? 0) * 100)} aria-valuemax={100}>
      <div style={{ width: `${Math.min(100, (card.progress ?? 0) * 100)}%` }} />
    </div>
  );
}

function Reward({ card }: { card: OrderCard }) {
  return (
    <div className="cb-orders__reward">
      <Sum card={card} />
      <Favour card={card} />
    </div>
  );
}

function Sum({ card }: { card: OrderCard }) {
  return <div className="cb-headline cb-mono">{card.reward}</div>;
}

function Favour({ card }: { card: OrderCard }) {
  return (
    <div className="cb-caption2 cb-secondary" style={card.favourGone ? { visibility: "hidden" } : undefined}>
      {card.favour}
    </div>
  );
}

/** Its space stays on a closed card. */
function MissNote({ card }: { card: OrderCard }) {
  return card.missNote ? (
    <div className="cb-orders__miss cb-caption2 cb-secondary">{card.missNote}</div>
  ) : null;
}

function OrderCardView({ card }: { card: OrderCard }) {
  return (
    <div className={cardClass(card)}>
      <div className="cb-orders__row cb-orders__row--head">
        <IssuerMark card={card} />
        <span className="cb-caption cb-secondary">{card.issuer}</span>
        <span className="cb-orders__grow" />
        <span className="cb-caption cb-secondary">{card.deadline}</span>
      </div>
      <div className="cb-orders__row cb-orders__row--body">
        <GoodIcon good={card.good} size={32} />
        <div className="cb-orders__grow">
          <div className="cb-headline">{card.title}</div>
          <div className="cb-subheadline cb-mono">
            {card.quantity} {card.goodName}
          </div>
        </div>
        <Reward card={card} />
      </div>
      <MissNote card={card} />
      {card.accepted ? (
        <Progress card={card} />
      ) : (
        // An offer keeps the bar's space, so accepting it moves no card below.
        <div className="cb-orders__progress cb-orders__progress--reserved" aria-hidden="true" />
      )}
      <div className="cb-orders__foot">
        {card.closed ? <div className="cb-orders__note cb-subheadline cb-semibold">{card.closed}</div> : null}
        <div className="cb-orders__layers">
          {card.shipRoom ? (
            <div className="cb-orders__layer cb-orders__layer--room" aria-hidden="true">
              <div className="cb-caption cb-secondary">{card.shipRoom.offerStatus}</div>
              <OfferButtons card={card} />
              <ShipNote text={card.shipRoom.note} />
            </div>
          ) : null}
          <div className="cb-orders__layer">
            <div className="cb-caption cb-secondary">{card.status}</div>
            {card.accepted && card.shipNote ? <ShipNote text={card.shipNote} link={card.plansRoute} /> : null}
            {card.accepted ? <AcceptedButtons card={card} /> : <OfferButtons card={card} />}
          </div>
        </div>
      </div>
    </div>
  );
}

function ShipNote({ text, link }: { text: string; link?: boolean }) {
  const words = (
    <>
      <Icon name="ferry.fill" size={12} />
      <span>{text}</span>
    </>
  );
  return link ? (
    <button type="button" className="cb-orders__ship cb-orders__ship--link cb-caption">
      {words}
    </button>
  ) : (
    <div className="cb-orders__ship cb-caption cb-secondary">{words}</div>
  );
}

function AcceptedButtons({ card }: { card: OrderCard }) {
  return (
    <div className="cb-orders__row cb-orders__actions">
      {card.byShip ? null : (
        <Button variant="borderedProminent" size="small" disabled={!card.canSend}>
          Send
        </Button>
      )}
      <span style={{ visibility: card.canAbandon ? "visible" : "hidden" }}>
        <Button variant="borderless" size="small" role="destructive">
          Abandon
        </Button>
      </span>
    </div>
  );
}

function OfferButtons({ card }: { card: OrderCard }) {
  return (
    <div className="cb-orders__row cb-orders__actions">
      <Button variant="borderedProminent" size="small" disabled={!card.canAccept}>
        Accept
      </Button>
      <Button variant="bordered" size="small">
        Decline
      </Button>
    </div>
  );
}

/** No title and no room kept for what an accepted order adds, so the first offer's buttons are in view. */
function CompactOrderCardView({ card }: { card: OrderCard }) {
  const byShip = card.accepted && card.byShip;
  const status = <div className="cb-caption cb-secondary">{card.status}</div>;
  const abandon = (
    <span style={{ visibility: card.canAbandon ? "visible" : "hidden" }}>
      <Button variant="borderless" role="destructive">
        Abandon
      </Button>
    </span>
  );
  const buttons = (
    <div className="cb-orders__halves">
      {card.accepted ? (
        <>
          {card.byShip ? null : (
            <Button variant="borderedProminent" disabled={!card.canSend} fullWidth>
              Send
            </Button>
          )}
          {abandon}
        </>
      ) : (
        <>
          <Button variant="borderedProminent" disabled={!card.canAccept} fullWidth>
            Accept
          </Button>
          <Button variant="bordered" fullWidth>
            Decline
          </Button>
        </>
      )}
    </div>
  );
  return (
    <div className={cardClass(card)} role="group" aria-label={`${card.issuer}: ${card.title}`}>
      <div className="cb-orders__row cb-orders__row--head">
        <IssuerMark card={card} />
        <span className="cb-caption cb-secondary">{card.issuer}</span>
        {card.byShip && !card.accepted ? <Icon name="ferry.fill" size={12} label="By ship" /> : null}
        <span className="cb-orders__grow" />
        <span className="cb-caption cb-secondary">{card.deadline}</span>
      </div>
      <div className="cb-orders__row cb-orders__row--body">
        <GoodIcon good={card.good} size={22} />
        <div className="cb-headline cb-orders__grow">
          {card.quantity} {card.goodName}
        </div>
        <div className="cb-orders__reward">
          <Sum card={card} />
        </div>
      </div>
      {/* What missing costs shares the favour's line, so the buttons stay in view. */}
      <div className="cb-orders__row cb-orders__row--cost">
        <MissNote card={card} />
        <span className="cb-orders__grow" />
        <Favour card={card} />
      </div>
      <div className="cb-orders__foot">
        {card.closed ? <div className="cb-orders__note cb-subheadline cb-semibold">{card.closed}</div> : null}
        {byShip ? (
          <>
            {card.shipNote ? <ShipNote text={card.shipNote} link={card.plansRoute} /> : null}
            <Progress card={card} />
            {status}
            {buttons}
          </>
        ) : (
          <>
            {buttons}
            {card.accepted ? <Progress card={card} /> : null}
            {status}
          </>
        )}
      </div>
    </div>
  );
}
