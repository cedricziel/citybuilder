import type { CSSProperties } from "react";
import { Button } from "../Button/Button";
import { SessionBanner } from "../SessionBanner/SessionBanner";
import "./TitleScreen.css";

export interface TitleScreenProps {
  /** The latest town and its year, e.g. "Greenhold · 1206". Omit when there is no save: Continue disappears. */
  continueSave?: string;
  /** Show "Your Towns" under Continue, as with at least one save. Default false. */
  showTowns?: boolean;
  /** Show Quit (macOS only). Default false. */
  showQuit?: boolean;
  /** Show "Campaigns" under "New Game…", which the game does once a chapter can be played. Default false. */
  showCampaigns?: boolean;
  /**
   * Apple TV, after sync kept both sides of a town: the banner over the
   * buttons, until OK.
   */
  keptTwice?: { title: string; description: string };
  style?: CSSProperties;
  onKeptTwiceClose?: () => void;
  onContinue?: () => void;
  onTowns?: () => void;
  onNewGame?: () => void;
  onCampaigns?: () => void;
  onSettings?: () => void;
  onQuit?: () => void;
}

/** The launch screen: serif "Citybuilder" wordmark over a column of 280px buttons. Fills its parent and scrolls when the buttons don't fit. */
export function TitleScreen({ continueSave, showTowns, showQuit, showCampaigns, keptTwice, style, onKeptTwiceClose, onContinue, onTowns, onNewGame, onCampaigns, onSettings, onQuit }: TitleScreenProps) {
  return (
    <div className="cb-title-screen" style={style}>
      <h1 className="cb-title-screen__wordmark">Citybuilder</h1>
      <div className="cb-title-screen__buttons">
        {keptTwice ? <SessionBanner {...keptTwice} resumeLabel="OK" onResume={onKeptTwiceClose ?? (() => {})} /> : null}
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
