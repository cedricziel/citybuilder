import { Glass } from "../Glass/Glass";
import "./UndoHold.css";

export interface UndoHoldProps {
  /** What was built and what an undo gives back, e.g. "House built · $50". */
  title: string;
  /** The game stands still after an undo: the title says it happens on resume, with no ring or hint. */
  waiting?: boolean;
  /** What to do. */
  hint?: string;
  /** How much of the one-second hold has passed, 0 to 1. */
  progress?: number;
}

/** Apple TV's label above the tool strip after a placement: holding select undoes it. Nothing in it takes focus. */
export function UndoHold({ title, waiting = false, hint = "Hold select to undo", progress = 0 }: UndoHoldProps) {
  return (
    <Glass shape="capsule" className={waiting ? "cb-undo-hold cb-undo-hold--waiting" : "cb-undo-hold"}>
      {!waiting && (
        <svg className="cb-undo-hold__ring" viewBox="0 0 40 40" aria-hidden="true">
          <circle cx="20" cy="20" r="17.5" />
          {progress > 0 && (
            <circle className="cb-undo-hold__fill" cx="20" cy="20" r="17.5" pathLength="1" strokeDasharray={`${progress} 1`} />
          )}
          <circle className="cb-undo-hold__button" cx="20" cy="20" r="9" />
        </svg>
      )}
      <span role="status">{title}</span>
      {!waiting && <span className="cb-undo-hold__hint">{hint}</span>}
    </Glass>
  );
}
