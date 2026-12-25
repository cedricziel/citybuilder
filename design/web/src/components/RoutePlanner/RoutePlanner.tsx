import { useState } from "react";
import { Button } from "../Button/Button";
import { Glass } from "../Glass/Glass";
import { Icon } from "../Icon/Icon";
import "./RoutePlanner.css";

export interface RoutePlannerPort {
  /** The island of the player's port, or the rival's town. */
  name: string;
  /** The rival town's colour; the player's gold when omitted. */
  colour?: string;
}

export interface RoutePlannerStop {
  /** "Your port on Ashford" or "Mosshold's port". */
  name: string;
  /** What the ship does there, a line each: "Buy 20 planks · $10 each". */
  goods?: string[];
}

export interface RoutePlannerProps {
  /** The port stops so far, in order. Water stops are only on the map. */
  stops?: RoutePlannerStop[];
  /** "Undo" has something to take back. A route of water stops alone lists none. */
  canUndo?: boolean;
  /** What to do next, or why a tap or "Commit" was refused. */
  message: string;
  /** The message is a refusal: red, with a warning sign. */
  warning?: boolean;
  /** Every port in the world but the last stop. Without one the button is off. */
  ports?: RoutePlannerPort[];
  /** The menu is open when the panel appears. */
  portsOpen?: boolean;
  /** The words, English by default. */
  words?: typeof english;
  onPort?: (name: string) => void;
  /** "Goods" in the row with this index. */
  onGoods?: (index: number) => void;
  onUndo?: () => void;
  onCancel?: () => void;
  onCommit?: () => void;
}

const english = {
  title: "New route",
  ports: "Ports",
  yours: "Your ports",
  neighbours: "Neighbours",
  undo: "Undo",
  cancel: "Cancel",
  commit: "Commit",
  goods: "Goods",
  noGoods: "No goods yet",
};

/**
 * The bottom panel while a route is planned. "Ports" lists every port by
 * name; picking one adds it as the next stop, with the water stops around land.
 * Each port is a row whose "Goods" button says what the ship carries there.
 */
export function RoutePlanner({
  stops = [],
  canUndo = stops.length > 0,
  message,
  warning,
  ports = [],
  portsOpen = false,
  words = english,
  onPort,
  onGoods,
  onUndo,
  onCancel,
  onCommit,
}: RoutePlannerProps) {
  const [open, setOpen] = useState(portsOpen);
  const groups = [
    { title: words.yours, ports: ports.filter((port) => !port.colour) },
    { title: words.neighbours, ports: ports.filter((port) => port.colour) },
  ].filter((group) => group.ports.length > 0);
  return (
    <div className="cb-route-planner">
      {open && groups.length > 0 ? (
        <div className="cb-route-planner__menu" role="menu">
          {groups.map((group) => (
            <div key={group.title} role="group" aria-label={group.title}>
              <div className="cb-route-planner__heading">{group.title}</div>
              {group.ports.map((port) => (
                <button
                  key={port.name}
                  type="button"
                  role="menuitem"
                  className="cb-route-planner__port"
                  onClick={() => {
                    setOpen(false);
                    onPort?.(port.name);
                  }}
                >
                  <span className="cb-route-planner__dot" style={{ background: port.colour }} />
                  {port.name}
                </button>
              ))}
            </div>
          ))}
        </div>
      ) : null}
      <Glass padding={12} className="cb-route-planner__panel">
        <div className="cb-route-planner__row">
          <strong className="cb-route-planner__title">{words.title}</strong>
          <Button icon="ferry.fill" disabled={groups.length === 0} onClick={() => setOpen(!open)}>
            {words.ports}
          </Button>
        </div>
        <div className={`cb-route-planner__message${warning ? " cb-route-planner__message--warning" : ""}`} role="status">
          <Icon name={warning ? "exclamationmark.triangle.fill" : "hand.tap"} size={18} />
          {message}
        </div>
        {stops.length > 0 ? (
          <ol className="cb-route-planner__stops">
            {stops.map((stop, index) => (
              <li key={index} className="cb-route-planner__stop">
                <span className="cb-route-planner__number">{index + 1}</span>
                <span className="cb-route-planner__words">
                  <strong>{stop.name}</strong>
                  {stop.goods?.length ? (
                    stop.goods.map((line) => <span key={line}>{line}</span>)
                  ) : (
                    <span className="cb-route-planner__no-goods">{words.noGoods}</span>
                  )}
                </span>
                {/* A port without goods asks for them. */}
                <Button variant={stop.goods?.length ? "bordered" : "borderedProminent"} onClick={() => onGoods?.(index)}>
                  {words.goods}
                </Button>
              </li>
            ))}
          </ol>
        ) : null}
        <div className="cb-route-planner__row">
          <Button icon="arrow.uturn.backward" disabled={!canUndo} onClick={onUndo}>
            <span className="cb-route-planner__undo">{words.undo}</span>
          </Button>
          <span className="cb-route-planner__actions">
            <Button onClick={onCancel}>{words.cancel}</Button>
            <Button variant="borderedProminent" onClick={onCommit}>
              {words.commit}
            </Button>
          </span>
        </div>
      </Glass>
    </div>
  );
}
