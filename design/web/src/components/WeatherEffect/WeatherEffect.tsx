import { useEffect, useRef, type CSSProperties } from "react";

/** The phone the particle counts are given for, in points. */
const PHONE_AREA = 375 * 667;

/** `count` particles on a phone; `size` is a flake's width or a drop's length, `speed` in points a second. */
const layers = {
  snow: [
    { count: 210, size: [1.4, 2], speed: [20, 30], alpha: 0.6, width: 0 },
    { count: 170, size: [2.4, 3.3], speed: [37, 52], alpha: 0.85, width: 0 },
    { count: 70, size: [4.2, 5.5], speed: [65, 85], alpha: 0.9, width: 0 },
  ],
  rain: [
    { count: 180, size: [6, 9], speed: [325, 375], alpha: 0.3, width: 0.6 },
    { count: 120, size: [11, 15], speed: [475, 550], alpha: 0.42, width: 0.8 },
    { count: 50, size: [18, 23], speed: [675, 750], alpha: 0.5, width: 1.2 },
  ],
} as const;

export interface WeatherEffectProps {
  kind: "snow" | "rain";
  /** Let it fall. Without it, and under reduced motion, only the light changes, as in the game. Default true. */
  animate?: boolean;
  style?: CSSProperties;
}

/**
 * Snowfall or rain as the game draws it over the map: three depths with gusts under a cooler light.
 * It fills its positioned parent. Rain's wet roads are `WorldBackdrop`'s part.
 */
export function WeatherEffect({ kind, animate = true, style }: WeatherEffectProps) {
  const ref = useRef<HTMLCanvasElement>(null);
  useEffect(() => {
    const canvas = ref.current;
    const context = canvas?.getContext("2d");
    if (!canvas || !context || !animate || matchMedia("(prefers-reduced-motion: reduce)").matches) return;
    const width = canvas.clientWidth;
    const height = canvas.clientHeight;
    const ratio = window.devicePixelRatio || 1;
    canvas.width = width * ratio;
    canvas.height = height * ratio;
    context.scale(ratio, ratio);
    const density = Math.min(Math.max((width * height) / PHONE_AREA, 0.5), 2);
    const between = ([from, to]: readonly [number, number]) => from + Math.random() * (to - from);
    const particles = layers[kind].flatMap((layer, depth) =>
      Array.from({ length: Math.round(layer.count * density) }, () => ({
        depth,
        layer,
        x: Math.random() * width,
        y: Math.random() * height,
        size: between(layer.size),
        speed: between(layer.speed),
        phase: Math.random() * 6.28,
      })),
    );
    let clock = 0;
    let last: number | undefined;
    let frame = requestAnimationFrame(function draw(now) {
      const elapsed = Math.min((now - (last ?? now)) / 1000, 0.1);
      last = now;
      clock += elapsed;
      const gust = Math.max(0, Math.sin(clock * 0.9) + 0.5 * Math.sin(clock * 2.3 + 1)) / 1.5;
      const slant = 0.16 + 0.1 * gust;
      context.clearRect(0, 0, width, height);
      for (const p of particles) {
        const fall = p.speed * elapsed;
        p.y += fall;
        p.x +=
          kind === "snow"
            ? ((14 + 40 * gust) * (0.6 + 0.3 * p.depth) + 9 * Math.sin(clock * 1.6 + p.phase)) * elapsed
            : fall * slant;
        if (p.y > height + 25) {
          p.y -= height + 50;
          p.x = Math.random() * width;
        }
        if (p.x > width + 25) p.x -= width + 50;
        context.globalAlpha = p.layer.alpha;
        context.beginPath();
        if (kind === "snow") {
          context.fillStyle = "#fff";
          context.strokeStyle = "rgba(69, 89, 125, 0.45)";
          context.lineWidth = 0.6;
          context.arc(p.x, p.y, p.size / 2, 0, 2 * Math.PI);
          context.stroke();
          context.fill();
        } else {
          context.strokeStyle = "rgb(204, 222, 240)";
          context.lineWidth = p.layer.width;
          context.moveTo(p.x, p.y);
          context.lineTo(p.x - slant * p.size, p.y - p.size);
          context.stroke();
        }
      }
      frame = requestAnimationFrame(draw);
    });
    return () => cancelAnimationFrame(frame);
  }, [kind, animate]);
  return (
    <span
      role="img"
      aria-label={kind === "snow" ? "Snowfall" : "Rain"}
      style={{
        position: "absolute",
        inset: 0,
        pointerEvents: "none",
        background: `rgba(70, 95, 130, ${kind === "snow" ? 0.2 : 0.13})`,
        ...style,
      }}
    >
      <canvas ref={ref} style={{ width: "100%", height: "100%", display: "block" }} />
    </span>
  );
}
