import { buildingSprites } from "../../generated/buildings";
import type { BuildingArt } from "../BuildingSprite/BuildingSprite";
import { Glass } from "../Glass/Glass";
import { Icon } from "../Icon/Icon";
import type { GameSpeed } from "../StatusPill/StatusPill";
import "./ThumbBar.css";
import { retina } from "../retina";

export type ThumbBarItem = "Build" | "Road" | "Demolish" | "Stocks" | "Done" | "Town" | "Gather" | "Craft";

export interface ThumbBarProps {
  /**
   * `rail`: a 56pt column on the left edge without labels (landscape). `dock`:
   * a 62pt row along the bottom (portrait). Default `dock`.
   */
  placement?: "rail" | "dock";
  /** The build tray is open: Done and the three categories take the four leading places. Default false. */
  building?: boolean;
  /** The highlighted item: the tray's category, the armed Road or Demolish, or Stocks. */
  active?: ThumbBarItem;
  /** Paused: the pause button is highlighted and reads Resume. Default false. */
  paused?: boolean;
  /** The running speed; a tap steps 1×, 2×, 3×. Default 1. */
  speed?: GameSpeed;
  onSelect?: (item: ThumbBarItem) => void;
  onTogglePause?: () => void;
  onSpeed?: (speed: GameSpeed) => void;
}

const art: Partial<Record<ThumbBarItem, BuildingArt>> = {
  Build: "house",
  Road: "road",
  Stocks: "warehouse",
  Town: "house",
  Gather: "lumberjack-hut",
  Craft: "sawmill",
};

const resting: ThumbBarItem[] = ["Build", "Demolish", "Road", "Stocks"];
const choosing: ThumbBarItem[] = ["Done", "Town", "Gather", "Craft"];

/**
 * The iPhone's thumb bar (`ThumbBarView` in CityUI): Build, Demolish, Road and
 * Stocks, or Done and the categories while the build tray is open. Pause and
 * Speed keep their places in both.
 */
export function ThumbBar({
  placement = "dock",
  building = false,
  active,
  paused = false,
  speed = 1,
  onSelect,
  onTogglePause,
  onSpeed,
}: ThumbBarProps) {
  const labels = placement === "dock";
  return (
    <Glass padding={4} className={`cb-thumb cb-thumb--${placement}`} style={{ borderRadius: 14 }}>
      {(building ? choosing : resting).map((item) => {
        const sprite = art[item];
        return (
          <Item key={item} label={item} labels={labels} on={active === item} onClick={() => onSelect?.(item)}>
            {sprite ? (
              <img {...retina(buildingSprites[sprite])} alt="" />
            ) : item === "Done" ? (
              <Icon name="chevron.down" size={20} />
            ) : (
              <Icon name="xmark" size={20} color="var(--cb-red)" />
            )}
          </Item>
        );
      })}
      <span className="cb-thumb__separator" />
      <Item label={paused ? "Resume" : "Pause"} labels={labels} on={paused} onClick={onTogglePause}>
        <Icon name={paused ? "play.fill" : "pause.fill"} size={20} />
      </Item>
      <Item label="Speed" name={`Game speed ${speed}×`} labels={labels} onClick={() => onSpeed?.(((speed % 3) + 1) as GameSpeed)}>
        <span className="cb-thumb__speed">{speed}×</span>
      </Item>
    </Glass>
  );
}

function Item({
  label,
  name,
  labels,
  on = false,
  onClick,
  children,
}: {
  label: string;
  /** The spoken label, where it says more than the visible one. */
  name?: string;
  labels: boolean;
  on?: boolean;
  onClick?: () => void;
  children: React.ReactNode;
}) {
  return (
    <button type="button" className={`cb-thumb__item ${on ? "cb-thumb__item--on" : ""}`} aria-label={name ?? label} aria-pressed={on} onClick={onClick}>
      <span className="cb-thumb__art">{children}</span>
      {labels ? <span className="cb-thumb__label">{label}</span> : null}
    </button>
  );
}
