import { Button } from "../Button/Button";
import { GoodIcon, type Good } from "../GoodIcon/GoodIcon";
import { Icon } from "../Icon/Icon";
import { InsetList } from "../InsetList/InsetList";
import { ShipSprite } from "../ShipSprite/ShipSprite";
import { Sheet } from "../Sheet/Sheet";
import "./IslandList.css";

export interface IslandListWish {
  /** "Your citizens want beer". */
  title: string;
  /** "Hops grow on Kelpwall". */
  detail: string;
  good: Good;
}

export interface IslandListIsland {
  name: string;
  /** "Home · 64 residents", "Your island · hops grow here". */
  detail: string;
  /** A rival town's colour; the player's gold when omitted. */
  colour?: string;
  /** The island to settle: its price stands where the others have a chevron. */
  price?: string;
}

export interface IslandListShip {
  /** "Ship 1". */
  name: string;
  /** "At anchor", "40 hops, from Kelpwall to Ashford". It wraps and is never cut. */
  detail: string;
  /** A ship of a home route: it has "Stop". */
  stop?: boolean;
  /** "Call back", on the settlers' ship. */
  callBack?: string;
}

export interface IslandListRoute {
  /** "Route 2". */
  title: string;
  /** "Your port (3, 4) → Redmarsh's port". */
  stops: string;
  /** "Active · 1 ship". */
  status: string;
}

export interface IslandListProps {
  /** A card behind the sheet holds the game: the first row says so and offers Resume. */
  held?: boolean;
  /** The town can pay for the island to settle: "You can settle Stillwick", above everything. */
  ready?: { title: string; detail: string };
  /** The open wish for the luxury, first in the list. */
  wish?: IslandListWish;
  islands?: IslandListIsland[];
  ships?: IslandListShip[];
  /** Routes but the home routes that sail. Without rows the section is gone. */
  routes?: IslandListRoute[];
  /** The line under the routes: "1 idle ship. Or tap a port and choose Route from here." */
  idleShips?: string;
  width?: number;
  height?: number;
  onResume?: () => void;
  onShow?: () => void;
  onIsland?: (index: number) => void;
  onShip?: (index: number) => void;
  onStop?: (index: number) => void;
  onReady?: () => void;
  onCallBack?: (index: number) => void;
  onPlan?: () => void;
  onDone?: () => void;
}

const chevron = <Icon name="chevron.right" size={13} color="var(--cb-secondary-label)" />;

/**
 * "Ships & islands": the sheet with the open wish, the player's and the rivals'
 * islands, the ships with their trips and the routes made by hand. A row leads
 * to what it names.
 */
export function IslandList({
  held,
  onResume,
  wish,
  islands = [],
  ships = [],
  routes = [],
  idleShips,
  width,
  height,
  onShow,
  onIsland,
  onShip,
  onStop,
  ready,
  onReady,
  onCallBack,
  onPlan,
  onDone,
}: IslandListProps) {
  return (
    <Sheet title="Ships & islands" width={width} height={height} onDone={onDone}>
      {held ? (
        <InsetList>
          <div className="cb-island-list__held">
            <span className="cb-island-list__held-text">
              <Icon name="pause.circle" size={18} />
              The game is stopped. Your changes take effect when you resume.
            </span>
            <Button onClick={onResume}>Resume</Button>
          </div>
        </InsetList>
      ) : null}
      {ready ? (
        <InsetList>
          <button type="button" className="cb-island-list__row cb-island-list__row--wish" onClick={onReady}>
            <span className="cb-island-list__icon">
              <ShipSprite heading="e" sailing={false} scale={0.5} />
            </span>
            <Words title={ready.title} detail={ready.detail} />
            {chevron}
          </button>
        </InsetList>
      ) : null}
      {wish ? (
        <InsetList>
          <button type="button" className="cb-island-list__row cb-island-list__row--wish" onClick={onShow}>
            <span className="cb-island-list__icon">
              <GoodIcon good={wish.good} size={32} />
            </span>
            <Words title={wish.title} detail={wish.detail} />
            <span className="cb-island-list__show">Show</span>
          </button>
        </InsetList>
      ) : null}
      <InsetList header="Islands">
        {islands.map((island, index) => (
          <button key={island.name} type="button" className="cb-island-list__row" onClick={() => onIsland?.(index)}>
            <span className="cb-island-list__icon">
              <span className="cb-island-list__dot" style={{ background: island.colour ?? "#d4a017" }} />
            </span>
            <Words title={island.name} detail={island.detail} />
            {island.price ? <b className="cb-mono">{island.price}</b> : chevron}
          </button>
        ))}
      </InsetList>
      <InsetList header="Ships">
        {ships.map((ship, index) => (
          <div key={ship.name} className="cb-island-list__ship">
            <button type="button" className="cb-island-list__row" onClick={() => onShip?.(index)}>
              <span className="cb-island-list__icon">
                <ShipSprite heading="e" sailing={false} scale={0.5} />
              </span>
              <Words title={ship.name} detail={ship.detail} />
              {ship.stop || ship.callBack ? null : chevron}
            </button>
            {ship.callBack ? (
              <Button variant="bordered" onClick={() => onCallBack?.(index)} style={{ minWidth: 44, minHeight: 44, marginRight: 12, whiteSpace: "nowrap" }}>
                {ship.callBack}
              </Button>
            ) : null}
            {ship.stop ? (
              <Button variant="bordered" onClick={() => onStop?.(index)} style={{ minWidth: 44, minHeight: 44, marginRight: 12 }}>
                Stop
              </Button>
            ) : null}
          </div>
        ))}
        <button type="button" className="cb-island-list__row" onClick={onPlan}>
          <span className="cb-island-list__icon">
            <Icon name="plus" size={18} color="var(--cb-accent)" />
          </span>
          <Words title="Plan a route yourself" detail="Several stops, or trade with rivals" />
          {chevron}
        </button>
      </InsetList>
      {routes.length > 0 ? (
        <>
          <InsetList header="Routes">
            {routes.map((route) => (
              <div key={route.title} className="cb-island-list__row">
                <Words title={route.title} detail={`${route.stops} · ${route.status}`} />
              </div>
            ))}
          </InsetList>
          {idleShips ? <div className="cb-island-list__footer">{idleShips}</div> : null}
        </>
      ) : null}
    </Sheet>
  );
}

function Words({ title, detail }: { title: string; detail: string }) {
  return (
    <span className="cb-island-list__words">
      <span className="cb-island-list__title">{title}</span>
      <span className="cb-island-list__detail">{detail}</span>
    </span>
  );
}
