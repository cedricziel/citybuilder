import { Glass } from "../Glass/Glass";
import { Icon } from "../Icon/Icon";
import { Button } from "../Button/Button";
import "./Coachmark.css";

export interface CoachmarkProps {
  /** The hint. Default "Long-press a tile to build" (iPad). The iPhone says "Tap Build and pick a house." */
  message?: string;
  /** Dismiss button title. Default "Got it". */
  action?: string;
  /** At accessibility text sizes the button goes below the sentence. */
  stacked?: boolean;
  onDismiss?: () => void;
}

/** The first-run hint at the bottom of the iOS game screen. Its sentence wraps to as many lines as it needs. */
export function Coachmark({ message = "Long-press a tile to build", action = "Got it", stacked, onDismiss }: CoachmarkProps) {
  return (
    <Glass shape={stacked ? "rounded" : "capsule"} padding={12} className={stacked ? "cb-coachmark cb-coachmark--stacked" : "cb-coachmark"}>
      <span className="cb-coachmark__sentence">
        <Icon name="hand.tap" size={20} />
        <span className="cb-coachmark__text">{message}</span>
      </span>
      <Button variant="borderedProminent" onClick={onDismiss} style={{ borderRadius: 999, fontSize: 15, minWidth: 44, minHeight: 44 }}>
        {action}
      </Button>
    </Glass>
  );
}
