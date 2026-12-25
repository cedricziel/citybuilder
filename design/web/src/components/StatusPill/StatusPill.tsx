import { Icon } from "../Icon/Icon";
import "./StatusPill.css";

export type GameSpeed = 1 | 2 | 3;

export interface StatusPillProps {
  /** Season and year, "Spring 1203". On a phone it is the row's last figure. Hidden when empty. */
  date?: string;
  /** Picks the symbol next to the date. Default `day`. */
  timeOfDay?: "dawn" | "day" | "dusk" | "night";
  /** Formatted balance: "$1,250", "-$40". */
  money: string;
  /** Residents, "84". */
  population: string;
  /** The island under the camera; off the phone its button opens the stocks tray. */
  island?: string;
  /** The stocks tray is open: the chevron points up. */
  stocksOpen?: boolean;
  /** Paused: the pause button fills with the accent and shows play. */
  paused?: boolean;
  /** The running speed. Default 1. */
  speed?: GameSpeed;
  /**
   * `pad` (50pt tall, the default), `mac` (40pt) or `phone` (a 44pt row without
   * controls, the date included: the `ThumbBar` has stocks, pause and speed).
   */
  device?: "pad" | "mac" | "phone";
  /**
   * A full bar. On an iPad the date keeps only its symbol and a person stands in
   * for the population's caption. On a Mac the pill closes up and the date keeps
   * its words; the island's name gives way, leaving its chevron. The figures
   * never shrink. Default false.
   */
  tight?: boolean;
  /**
   * A phone in portrait with something to list: the island's name is a button,
   * with a chevron, that opens "Ships & islands".
   */
  onOpenIslands?: () => void;
  onTogglePause?: () => void;
  onSpeed?: (speed: GameSpeed) => void;
  onToggleStocks?: () => void;
}

const symbols = { dawn: "sunrise.fill", day: "sun.max.fill", dusk: "sunset.fill", night: "moon.stars.fill" } as const;

/**
 * Date, money, population, island and game speed in one thin-material capsule at the
 * top of the game screen; the island opens the stocks tray. On a phone it is a row of
 * figures, where the island's name can open "Ships & islands".
 */
export function StatusPill({
  date,
  timeOfDay = "day",
  money,
  population,
  island,
  stocksOpen = false,
  paused = false,
  speed = 1,
  device = "pad",
  tight = false,
  onOpenIslands,
  onTogglePause,
  onSpeed,
  onToggleStocks,
}: StatusPillProps) {
  if (device === "phone") {
    return (
      <div className="cb-status-pill cb-status-pill--phone">
        <Stat label="Money" value={money} mono />
        <Stat label="Pop." value={population} mono />
        {island && onOpenIslands ? (
          <button type="button" className="cb-status-pill__islands" aria-label={`Ships & islands, ${island}`} onClick={onOpenIslands}>
            <span className="cb-status-pill__island-name">
              <Stat label="Island" value={island} />
            </span>
            <span className="cb-status-pill__chevron">
              <Icon name="chevron.down" size={11} />
            </span>
          </button>
        ) : island ? (
          <span className="cb-status-pill__island-name">
            <Stat label="Island" value={island} />
          </span>
        ) : null}
        {date ? <Stat label="Date" value={date} /> : null}
      </div>
    );
  }
  const squeezed = tight && device === "pad";
  const closedUp = tight && device === "mac";
  return (
    <div className={`cb-status-pill cb-status-pill--${device} ${closedUp ? "cb-status-pill--closed-up" : ""}`}>
      {date ? (
        <span className="cb-status-pill__date">
          <Icon name={symbols[timeOfDay]} size={14} />
          {squeezed ? null : <span>{date}</span>}
        </span>
      ) : null}
      <Stat label="Money" value={money} mono />
      <Stat label="Pop." value={population} symbol={squeezed ? "person.fill" : undefined} mono />
      {island ? (
        <button
          type="button"
          className="cb-status-pill__island"
          aria-label={closedUp ? `Stocks of ${island}` : undefined}
          aria-expanded={stocksOpen}
          onClick={onToggleStocks}
        >
          {closedUp ? null : (
            <span className="cb-status-pill__island-name">
              <Stat label="Island" value={island} />
            </span>
          )}
          <span className={`cb-status-pill__chevron ${stocksOpen ? "cb-status-pill__chevron--open" : ""}`}>
            <Icon name="chevron.down" size={11} />
          </span>
        </button>
      ) : null}
      <SpeedControl paused={paused} speed={speed} onTogglePause={onTogglePause} onSpeed={onSpeed} />
    </div>
  );
}

function Stat({ label, value, mono, symbol }: { label: string; value: string; mono?: boolean; symbol?: "person.fill" }) {
  return (
    <span className="cb-status-pill__stat">
      {symbol ? (
        <span className="cb-status-pill__symbol">
          <Icon name={symbol} size={9} label={label} />
        </span>
      ) : (
        <span className="cb-status-pill__caption">{label}</span>
      )}
      <span className={`cb-status-pill__value ${mono ? "cb-mono" : ""}`}>{value}</span>
    </span>
  );
}

export interface SpeedControlProps {
  paused?: boolean;
  speed?: GameSpeed;
  onTogglePause?: () => void;
  onSpeed?: (speed: GameSpeed) => void;
}

/** Pause plus 1×, 2× and 3× in a nested capsule; choosing a speed resumes. */
export function SpeedControl({ paused = false, speed = 1, onTogglePause, onSpeed }: SpeedControlProps) {
  const speeds: GameSpeed[] = [1, 2, 3];
  return (
    <span className="cb-speed">
      <button
        type="button"
        className={`cb-speed__pause ${paused ? "cb-speed__pause--on" : ""}`}
        aria-label={paused ? "Resume" : "Pause"}
        onClick={onTogglePause}
      >
        <Icon name={paused ? "play.fill" : "pause.fill"} size={15} />
      </button>
      {speeds.map((option) => (
        <button
          type="button"
          key={option}
          className={`cb-speed__segment ${!paused && speed === option ? "cb-speed__segment--on" : ""}`}
          aria-pressed={!paused && speed === option}
          onClick={() => onSpeed?.(option)}
        >
          {option}×
        </button>
      ))}
    </span>
  );
}
