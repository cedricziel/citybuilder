import "./RejectionBanner.css";

export interface RejectionBannerProps {
  /** Why the placement failed, e.g. "Needs a road" or "Not enough money". */
  message: string;
  /** No refusal but news in its place, in neutral ink: "Tree removed · $25 back". Default false. */
  neutral?: boolean;
}

/** The red capsule naming why the last placement was rejected, or in neutral ink what a removal paid back. Shown for 2.5 s in the app. */
export function RejectionBanner({ message, neutral = false }: RejectionBannerProps) {
  return (
    <div className={neutral ? "cb-rejection cb-rejection--neutral" : "cb-rejection"} role="status" aria-label={neutral ? message : `Can't place: ${message}`}>
      {message}
    </div>
  );
}
