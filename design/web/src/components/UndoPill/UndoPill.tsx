import { Glass } from "../Glass/Glass";
import "./UndoPill.css";

export interface UndoPillProps {
  /** What was built and what an undo gives back, e.g. "House built · $50". */
  title: string;
  /** Undo was tapped while paused: the title says it happens on resume, with no button. */
  waiting?: boolean;
  /** The button's label. */
  action?: string;
  onUndo?: () => void;
}

/** The pill above the build controls after a placement on iPhone and iPad, for ten seconds of play. */
export function UndoPill({ title, waiting = false, action = "Undo", onUndo }: UndoPillProps) {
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
