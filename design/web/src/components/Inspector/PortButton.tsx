import type { ReactNode } from "react";
import "./PortButton.css";

/** `PortButtonStyle`: green for the next step, paper for the rest, at least 44px tall. */
export function PortButton({
  primary,
  label,
  disabled,
  onClick,
  children,
}: {
  primary?: boolean;
  /** What a screen reader says, when the visible title is not enough. */
  label?: string;
  disabled?: boolean;
  onClick?: () => void;
  children: ReactNode;
}) {
  return (
    <button type="button" className={`cb-port-button${primary ? " cb-port-button--primary" : ""}`} aria-label={label} disabled={disabled} onClick={onClick}>
      {children}
    </button>
  );
}
