import type { CSSProperties } from "react";
import { Button } from "../Button/Button";
import "./TitleScreen.css";

export interface TitleScreenProps {
  /** The latest save's name, e.g. "Greenhold — Spring 1206". Omit when there is no save: Continue disappears. */
  continueSave?: string;
  /** Show "Your Towns" under Continue, as with two or more saves. Default false. */
  showTowns?: boolean;
  /** Show Quit (macOS only). Default false. */
  showQuit?: boolean;
  /** Show "Campaigns" under "New Game…", which the game does once a chapter can be played. Default false. */
  showCampaigns?: boolean;
  style?: CSSProperties;
  onContinue?: () => void;
  onTowns?: () => void;
  onNewGame?: () => void;
  onCampaigns?: () => void;
  onSettings?: () => void;
  onQuit?: () => void;
}

/** The launch screen: serif "Citybuilder" wordmark over a column of 280px buttons. Fills its parent and scrolls when the buttons don't fit. */
export function TitleScreen({ continueSave, showTowns, showQuit, showCampaigns, style, onContinue, onTowns, onNewGame, onCampaigns, onSettings, onQuit }: TitleScreenProps) {
  return (
    <div className="cb-title-screen" style={style}>
      <h1 className="cb-title-screen__wordmark">Citybuilder</h1>
      <div className="cb-title-screen__buttons">
        {continueSave ? (
          <button type="button" className="cb-title-screen__continue" onClick={onContinue}>
            <span className="cb-title-screen__continue-title">Continue</span>
            <span className="cb-title-screen__continue-save">{continueSave}</span>
          </button>
        ) : null}
        {showTowns ? (
          <Button variant="bordered" fullWidth onClick={onTowns}>
            Your Towns
          </Button>
        ) : null}
        <Button variant="bordered" fullWidth onClick={onNewGame}>
          New Game…
        </Button>
        {showCampaigns ? (
          <Button variant="bordered" fullWidth onClick={onCampaigns}>
            Campaigns
          </Button>
        ) : null}
        <Button variant="bordered" fullWidth onClick={onSettings}>
          Settings
        </Button>
        {showQuit ? (
          <Button variant="bordered" fullWidth onClick={onQuit}>
            Quit
          </Button>
        ) : null}
      </div>
    </div>
  );
}
