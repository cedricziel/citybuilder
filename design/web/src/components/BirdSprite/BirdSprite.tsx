import { useEffect, useState, type CSSProperties } from "react";
import { birdShadowSprite } from "../../generated/birdShadow";
import { unitSprites } from "../../generated/units";

/** The screen direction a bird flies, of eight. */
export type BirdHeading = "e" | "ne" | "n" | "nw" | "w" | "sw" | "s" | "se";

export interface BirdSpriteProps {
  /** A `rook` over the town or a `gull` by the shore. Default `rook`. */
  kind?: "rook" | "gull";
  /** Default `se`. */
  heading?: BirdHeading;
  /** Beat in short runs and glide between them. Off, the bird glides. Default true. */
  animate?: boolean;
  /** Scale over the 32x32 cell. Default 1. */
  scale?: number;
  style?: CSSProperties;
}

/** The game's `BirdKind` timing; frame 1 is the level glide pose. */
const timing = {
  rook: { secondsPerFrame: 0.1, beats: 3, glide: 0.9 },
  gull: { secondsPerFrame: 0.14, beats: 2, glide: 1.8 },
};
const glideFrame = 1;

/** A bird in flight with its small soft shadow. It holds still under reduced motion. */
export function BirdSprite({ kind = "rook", heading = "se", animate = true, scale = 1, style }: BirdSpriteProps) {
  const [frame, setFrame] = useState(glideFrame);
  useEffect(() => {
    const reduced = typeof window !== "undefined" && window.matchMedia?.("(prefers-reduced-motion: reduce)").matches;
    if (!animate || reduced) {
      setFrame(glideFrame);
      return;
    }
    const { secondsPerFrame, beats, glide } = timing[kind];
    const beating = beats * 4 * secondsPerFrame;
    const start = performance.now();
    const timer = window.setInterval(() => {
      const t = ((performance.now() - start) / 1000) % (beating + glide);
      setFrame(t < beating ? Math.floor(t / secondsPerFrame) % 4 : glideFrame);
    }, (secondsPerFrame * 1000) / 2);
    return () => window.clearInterval(timer);
  }, [animate, kind]);
  return (
    <span style={{ position: "relative", display: "block", width: 32, height: 32, zoom: scale, ...style }}>
      {/* The shadow lies 24 points right of and 56 below the bird's centre, as in the game. */}
      <img className="cb-pixel" src={birdShadowSprite} alt="" width={16} height={8} style={{ position: "absolute", left: 32, top: 68 }} />
      <img
        className="cb-pixel"
        src={unitSprites[`bird-${kind}-${heading}`][frame]}
        alt={`${kind} flying ${heading}`}
        width={32}
        height={32}
        style={{ position: "relative", display: "block" }}
      />
    </span>
  );
}
