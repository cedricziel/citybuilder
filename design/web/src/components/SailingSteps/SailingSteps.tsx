import { Glass } from "../Glass/Glass";
import { Icon } from "../Icon/Icon";
import "../FirstStepsCard/FirstStepsCard.css";
import "./SailingSteps.css";

export interface SailingStep {
  /** "Build a port on Kelpwall", "Bring the hops home" ... */
  title: string;
  /** One caption line saying why. A met step has none. */
  reason?: string;
  /** Met: a green filled check and a secondary title. */
  met?: boolean;
}

export interface SailingStepsProps {
  /** The four steps in order. Default: the northern culture's, none met. */
  steps?: SailingStep[];
  /** The one-line capsule of a narrow or short screen: "Set sail 1/4". */
  collapsed?: boolean;
  /** An open step was tapped: the camera goes to its island. */
  onStep?: (index: number) => void;
  /** The card's close button. */
  onHide?: () => void;
  /** The capsule was tapped: show the card. */
  onExpand?: () => void;
}

/** The steps to the first beer, none met. */
export const defaultSailingSteps: SailingStep[] = [
  { title: "Build a port on Kelpwall", reason: "Ships load and unload there." },
  { title: "Plant 2 hop gardens beside it", reason: "Their hops go straight to the port." },
  { title: "Build a port and a brewery in Ashford", reason: "The brewery turns hops into beer." },
  { title: "Bring the hops home", reason: "Tap the port on Kelpwall." },
];

/**
 * The "Set sail" card an island game shows in the First steps guide's place
 * after "Show me": the same glass card without its ledger. An open step is a
 * button.
 */
export function SailingSteps({ steps = defaultSailingSteps, collapsed = false, onStep, onHide, onExpand }: SailingStepsProps) {
  const metCount = steps.filter((step) => step.met).length;
  if (collapsed) {
    return (
      <button type="button" className="cb-first-steps-capsule" onClick={onExpand}>
        <Glass shape="capsule" padding="0 12px" className="cb-first-steps-capsule__glass">
          <span className="cb-first-steps-capsule__title">
            Set sail {metCount}/{steps.length}
          </span>
        </Glass>
      </button>
    );
  }
  return (
    <Glass radius={12} padding="12px 14px" className="cb-first-steps">
      <div className="cb-first-steps__header">
        <span className="cb-headline">Set sail</span>
        <span className="cb-first-steps__count">
          {metCount}/{steps.length}
        </span>
        <span style={{ flex: 1 }} />
        <button type="button" className="cb-first-steps__hide" aria-label="Hide the sailing steps" onClick={onHide}>
          <Glass shape="circle" padding={8} style={{ display: "flex" }}>
            <Icon name="xmark" size={13} />
          </Glass>
        </button>
      </div>
      {steps.map((step, index) => {
        const row = (
          <>
            <Icon
              name={step.met ? "checkmark.circle.fill" : "circle"}
              size={15}
              color={step.met ? "var(--cb-green)" : "var(--cb-secondary-label)"}
              style={{ verticalAlign: "-0.2em" }}
            />
            <span className="cb-first-steps__text">
              <span className={`cb-first-steps__title ${step.met ? "cb-secondary" : ""}`}>{step.title}</span>
              {step.met || !step.reason ? null : <span className="cb-caption cb-secondary">{step.reason}</span>}
            </span>
          </>
        );
        return step.met ? (
          <div key={step.title} className="cb-first-steps__step cb-sailing-steps__step">
            {row}
          </div>
        ) : (
          <button key={step.title} type="button" className="cb-first-steps__step cb-sailing-steps__step" onClick={() => onStep?.(index)}>
            {row}
          </button>
        );
      })}
    </Glass>
  );
}
