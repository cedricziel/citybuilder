import { Glass } from "../Glass/Glass";
import "./PerfOverlay.css";

export interface PerfOverlayProps {
  /** Average time between frames over the last 10 s, in ms. Omit before the second frame. */
  averageMs?: number;
  /** Longest time between frames over the last 10 s, in ms. */
  worstMs?: number;
  /** Frames over 34 ms in the last 10 s. */
  slowFrames?: number;
  /** Last tick's wall-clock time in ms. Omit before the first tick. */
  tickMs?: number;
}

/** The performance reading that Settings switches on: two lines of frame and tick times over the map. */
export function PerfOverlay({ averageMs, worstMs, slowFrames = 0, tickMs }: PerfOverlayProps) {
  return (
    <Glass radius={6} padding={6} className="cb-perf">
      <div>
        avg {averageMs?.toFixed(0) ?? "–"} · worst {worstMs?.toFixed(0) ?? "–"} ms
      </div>
      <div>
        {slowFrames} over 34 ms · tick {tickMs?.toFixed(1) ?? "–"} ms
      </div>
    </Glass>
  );
}
