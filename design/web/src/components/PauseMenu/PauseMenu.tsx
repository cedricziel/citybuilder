import { Icon, type IconName } from "../Icon/Icon";
import { Sheet } from "../Sheet/Sheet";
import "./PauseMenu.css";

export interface PauseAction {
  label: string;
  icon: IconName;
  destructive?: boolean;
}

export interface PauseMenuProps {
  /** Rows in order. Default: Resume, Save Game, Settings, Quit to Title. Add Quit (`power`, destructive) on the Mac. */
  actions?: PauseAction[];
  /** Transient feedback under the rows, e.g. "Saved." (cleared after 2 s in the app). */
  status?: string;
  /** Caption under the status once the game has autosaved, e.g. "Autosaved 2 minutes ago". */
  autosaved?: string;
  width?: number;
  /** Ask whether to leave anyway, after the save made by Quit to Title failed. */
  unsavedQuit?: boolean;
  onAction?: (label: string) => void;
}

export const defaultPauseActions: PauseAction[] = [
  { label: "Resume", icon: "play.fill" },
  { label: "Save Game", icon: "tray.and.arrow.down" },
  { label: "Settings", icon: "gear" },
  { label: "Quit to Title", icon: "house" },
];

/** The modal pause sheet: "Game Paused" over full-width tinted action rows. */
export function PauseMenu({ actions = defaultPauseActions, status, autosaved, width, unsavedQuit, onAction }: PauseMenuProps) {
  return (
    <Sheet doneLabel={null} background="plain" width={width} style={{ minHeight: 320 }}>
      <div className="cb-pause">
        <div className="cb-pause__title">Game Paused</div>
        <div className="cb-pause__actions">
          {actions.map((action) => (
            <button
              key={action.label}
              type="button"
              className={`cb-pause__row ${action.destructive ? "cb-pause__row--destructive" : ""}`}
              onClick={() => onAction?.(action.label)}
            >
              <span className="cb-pause__icon">
                <Icon name={action.icon} size={17} />
              </span>
              {action.label}
            </button>
          ))}
        </div>
        {status ? <div className="cb-pause__status">{status}</div> : null}
        {autosaved ? <div className="cb-pause__status">{autosaved}</div> : null}
        {unsavedQuit ? (
          <div className="cb-pause__confirm" role="alertdialog" aria-label="The town couldn't be saved">
            <div className="cb-pause__confirm-title">The town couldn't be saved</div>
            <div className="cb-pause__status">Quit anyway and lose your unsaved progress?</div>
            <button type="button" className="cb-pause__row cb-pause__row--destructive" onClick={() => onAction?.("Quit Anyway")}>
              Quit Anyway
            </button>
            <button type="button" className="cb-pause__row" onClick={() => onAction?.("Stay")}>
              Stay
            </button>
          </div>
        ) : null}
      </div>
    </Sheet>
  );
}
