import { Glass } from "../Glass/Glass";
import "./UndoPill.css";

export interface UndoPillProps {
  /** What was built and what an undo gives back, e.g. "House placed · $50". */
  title: string;
  /** Undo was tapped while paused: the title says it happens on resume, with no button. */
  waiting?: boolean;
  /** No room for the title, as on a narrow landscape iPhone: the arrow and the button's label alone. */
  compact?: boolean;
  /** The button's label. */
  action?: string;
  onUndo?: () => void;
}

/** The pill above the build controls after a placement on iPhone and iPad, for ten seconds of play. */
export function UndoPill({ title, waiting = false, compact = false, action = "Undo", onUndo }: UndoPillProps) {
  if (compact && !waiting) {
    return (
      <Glass shape="capsule" className="cb-undo cb-undo--compact">
        <button type="button" className="cb-undo__action" aria-label={`${action}: ${title}`} onClick={onUndo}>
          <span aria-hidden="true">↩︎ </span>
          {action}
        </button>
      </Glass>
    );
  }
  return (
    <Glass shape="capsule" className={waiting ? "cb-undo cb-undo--waiting" : "cb-undo"}>
      <span role="status">{title}</span>
      {!waiting && (
        <button type="button" className="cb-undo__action" onClick={onUndo}>
          {action}
        </button>
      )}
    </Glass>
  );
}
