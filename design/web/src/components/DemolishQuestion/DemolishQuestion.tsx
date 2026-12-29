import { Glass } from "../Glass/Glass";
import "./DemolishQuestion.css";

export interface DemolishQuestionProps {
  /** "Demolish 3 road tiles?", "Demolish Sawmill?", or "Remove 6 trees?". */
  title: string;
  /** "You get $6 back.", or "You get nothing back." */
  message: string;
  /** The destructive answer. "Remove" where only decorations go. Default "Demolish". */
  confirmLabel?: string;
  /** "Keep" where only decorations go. Default "Cancel". */
  cancelLabel?: string;
  onConfirm?: () => void;
  onCancel?: () => void;
}

/**
 * The iPhone's demolish question (`DemolishQuestionView` in CityUI). It takes
 * the place of the tool strip and thumb bar and dims nothing, so the marked
 * tiles stay in view. Full width along the bottom in portrait, 372px in the
 * bottom trailing corner in landscape. Buttons that do not fit side by side
 * stack, Demolish on top. iPad, Mac and Apple TV ask in a system dialog.
 */
export function DemolishQuestion({
  title,
  message,
  confirmLabel = "Demolish",
  cancelLabel = "Cancel",
  onConfirm,
  onCancel,
}: DemolishQuestionProps) {
  return (
    <Glass padding="14px 16px" style={{ borderRadius: 24 }} className="cb-demolish-question">
      <div role="alertdialog" aria-label={title} aria-description={message}>
        <div className="cb-demolish-question__title">{title}</div>
        <div className="cb-demolish-question__message">{message}</div>
        <div className="cb-demolish-question__buttons">
          <button type="button" onClick={onCancel}>
            {cancelLabel}
          </button>
          <button type="button" className="cb-demolish-question__confirm" onClick={onConfirm}>
            {confirmLabel}
          </button>
        </div>
      </div>
    </Glass>
  );
}
