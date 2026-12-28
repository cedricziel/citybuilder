import type { CSSProperties, ReactElement } from "react";

/** SF Symbol names the app uses, drawn as inline SVG. */
export type IconName =
  | "pause.fill"
  | "pause.circle"
  | "play.fill"
  | "gearshape.fill"
  | "gear"
  | "book.fill"
  | "flag.checkered"
  | "lock.fill"
  | "checkmark"
  | "checkmark.circle.fill"
  | "circle"
  | "hourglass"
  | "xmark"
  | "hand.tap"
  | "ellipsis.circle"
  | "laurel.leading"
  | "house"
  | "power"
  | "tray.and.arrow.down"
  | "sun.max.fill"
  | "sunrise.fill"
  | "sunset.fill"
  | "moon.stars.fill"
  | "camera.macro"
  | "leaf.fill"
  | "snowflake"
  | "eye"
  | "arrow.right"
  | "arrow.uturn.backward"
  | "clock"
  | "exclamationmark.triangle.fill"
  | "arrow.up.right"
  | "arrow.down.right"
  | "arrow.down.left"
  | "arrow.up.left"
  | "chevron.down"
  | "chevron.right"
  | "chevron.up"
  | "hammer.fill"
  | "trophy.fill"
  | "chart.xyaxis.line"
  | "map.fill"
  | "map"
  | "ferry.fill"
  | "road.lanes"
  | "plus"
  | "scroll.fill"
  | "person.fill"
  | "party.popper.fill";

export interface IconProps {
  /** The SF Symbol name as written in the Swift code, e.g. `"flag.checkered"`. */
  name: IconName;
  /** Glyph size in px (the symbol's point size). Default 17, body text. */
  size?: number;
  /** Any CSS color; defaults to the current text color. */
  color?: string;
  /** Accessible label. Omit for decorative icons next to text. */
  label?: string;
  style?: CSSProperties;
}

const stroke = { fill: "none", stroke: "currentColor", strokeWidth: 2, strokeLinecap: "round", strokeLinejoin: "round" } as const;

function arrow(rotate: number): ReactElement {
  return (
    <g transform={`rotate(${rotate} 12 12)`} {...stroke} strokeWidth={2.6}>
      <path d="M6 18 18 6" />
      <path d="M8.5 6H18v9.5" />
    </g>
  );
}

const glyphs: Record<IconName, ReactElement> = {
  "pause.fill": (
    <g fill="currentColor">
      <rect x="6" y="4" width="4.2" height="16" rx="1.2" />
      <rect x="13.8" y="4" width="4.2" height="16" rx="1.2" />
    </g>
  ),
  "pause.circle": (
    <g>
      <circle cx="12" cy="12" r="9.5" fill="none" stroke="currentColor" strokeWidth="1.8" />
      <rect x="8.8" y="8" width="2.2" height="8" rx="0.8" fill="currentColor" />
      <rect x="13" y="8" width="2.2" height="8" rx="0.8" fill="currentColor" />
    </g>
  ),
  "play.fill": <path fill="currentColor" d="M7 4.6v14.8c0 .8.9 1.3 1.6.9l12-7.4c.6-.4.6-1.4 0-1.8l-12-7.4C7.9 3.3 7 3.8 7 4.6Z" />,
  "gearshape.fill": (
    <g fill="currentColor">
      <path
        fillRule="evenodd"
        d="M10.3 2h3.4l.5 2.6 1.6.7 2.2-1.5 2.4 2.4-1.5 2.2.7 1.6 2.6.5v3.4l-2.6.5-.7 1.6 1.5 2.2-2.4 2.4-2.2-1.5-1.6.7-.5 2.6h-3.4l-.5-2.6-1.6-.7-2.2 1.5-2.4-2.4 1.5-2.2-.7-1.6L2 13.7v-3.4l2.6-.5.7-1.6-1.5-2.2 2.4-2.4 2.2 1.5 1.6-.7ZM12 8.4a3.6 3.6 0 1 0 0 7.2 3.6 3.6 0 0 0 0-7.2Z"
      />
    </g>
  ),
  gear: (
    <g {...stroke} strokeWidth={1.6}>
      <path d="M10.3 2.8h3.4l.5 2.3 1.6.7 2-1.3 2.4 2.4-1.3 2 .7 1.6 2.3.5v3.4l-2.3.5-.7 1.6 1.3 2-2.4 2.4-2-1.3-1.6.7-.5 2.3h-3.4l-.5-2.3-1.6-.7-2 1.3-2.4-2.4 1.3-2-.7-1.6-2.3-.5v-3.4l2.3-.5.7-1.6-1.3-2 2.4-2.4 2 1.3 1.6-.7Z" />
      <circle cx="12" cy="12" r="3.2" />
    </g>
  ),
  "book.fill": (
    <g fill="currentColor">
      <path d="M11.2 6.3C9 4.6 6 4.1 2.6 4.6c-.4.1-.6.4-.6.8v12.9c0 .5.4.8.9.7 3-.5 5.7 0 8.3 1.6Z" />
      <path d="M12.8 6.3c2.2-1.7 5.2-2.2 8.6-1.7.4.1.6.4.6.8v12.9c0 .5-.4.8-.9.7-3-.5-5.7 0-8.3 1.6Z" />
    </g>
  ),
  "scroll.fill": (
    <g>
      <path
        fill="currentColor"
        d="M7.5 4.5h10a2.5 2.5 0 0 1 2.5 2.5v1.5h-3V7a.5.5 0 0 0-.5-.5H8.2A2.5 2.5 0 0 1 7.5 4.5Z"
      />
      <path fill="currentColor" d="M5.5 6.5c1.4 0 2.5 1.1 2.5 2.5v9.5a1 1 0 0 0 2 0V17h8.5a1.5 1.5 0 0 1 1.5 1.5A2.5 2.5 0 0 1 17.5 21H8a3 3 0 0 1-3-3V9c0-.8-.7-1.5-1.5-1.5Z" />
      <path d="M11 10.5h5.5M11 13.5h5.5" {...stroke} strokeWidth={1.6} stroke="var(--cb-bg-elevated, #fff)" />
    </g>
  ),
  "flag.checkered": (
    <g>
      <path d="M5 21V3.5" {...stroke} />
      <rect x="5.8" y="4" width="14" height="10" rx="1" fill="none" stroke="currentColor" strokeWidth="1.6" />
      <g fill="currentColor">
        <rect x="5.8" y="4" width="3.5" height="3.33" />
        <rect x="12.8" y="4" width="3.5" height="3.33" />
        <rect x="9.3" y="7.33" width="3.5" height="3.33" />
        <rect x="16.3" y="7.33" width="3.5" height="3.33" />
        <rect x="5.8" y="10.66" width="3.5" height="3.33" />
        <rect x="12.8" y="10.66" width="3.5" height="3.33" />
      </g>
    </g>
  ),
  "lock.fill": (
    <g>
      <path d="M8 10.5V8a4 4 0 0 1 8 0v2.5" {...stroke} strokeWidth={2.2} />
      <rect x="5" y="10" width="14" height="11" rx="2.4" fill="currentColor" />
    </g>
  ),
  checkmark: <path d="m4.5 12.5 5 5 10-11" {...stroke} strokeWidth={2.8} />,
  "checkmark.circle.fill": (
    <g>
      <circle cx="12" cy="12" r="10" fill="currentColor" />
      <path d="m7.4 12.3 3.1 3.1 6.1-6.8" fill="none" stroke="var(--cb-bg-elevated, #fff)" strokeWidth="2.2" strokeLinecap="round" strokeLinejoin="round" />
    </g>
  ),
  circle: <circle cx="12" cy="12" r="9.5" {...stroke} strokeWidth={1.6} />,
  hourglass: (
    <g {...stroke} strokeWidth={1.8}>
      <path d="M6 3h12M6 21h12" />
      <path d="M7.5 3v2.5c0 2.2 1.8 4 4.5 6.5 2.7-2.5 4.5-4.3 4.5-6.5V3M7.5 21v-2.5c0-2.2 1.8-4 4.5-6.5 2.7 2.5 4.5 4.3 4.5 6.5V21" />
    </g>
  ),
  xmark: (
    <g {...stroke} strokeWidth={2.8}>
      <path d="M6 6l12 12M18 6 6 18" />
    </g>
  ),
  "hand.tap": (
    <g {...stroke} strokeWidth={1.6}>
      <path d="M10 13V5.5a1.6 1.6 0 0 1 3.2 0V11l4.3.9a2 2 0 0 1 1.6 2.2l-.6 4.4a3 3 0 0 1-3 2.5h-3.6a3 3 0 0 1-2.4-1.2L6 15.5a1.5 1.5 0 0 1 2.1-2.1Z" />
      <path d="M7.6 6.2a4.2 4.2 0 0 1 7.8 0" />
    </g>
  ),
  "ellipsis.circle": (
    <g>
      <circle cx="12" cy="12" r="9.5" {...stroke} strokeWidth={1.6} />
      <g fill="currentColor">
        <circle cx="7.6" cy="12" r="1.4" />
        <circle cx="12" cy="12" r="1.4" />
        <circle cx="16.4" cy="12" r="1.4" />
      </g>
    </g>
  ),
  "laurel.leading": (
    <g>
      <path d="M16.5 21.5C10 19.5 6.3 14.6 6.3 9.2c0-2.6.9-5 2.4-6.9" {...stroke} strokeWidth={1.4} />
      <g fill="currentColor">
        <ellipse cx="13.2" cy="19.6" rx="1.25" ry="2.5" transform="rotate(-35 13.2 19.6)" />
        <ellipse cx="10.4" cy="17.6" rx="1.25" ry="2.5" transform="rotate(-55 10.4 17.6)" />
        <ellipse cx="8.4" cy="14.8" rx="1.25" ry="2.5" transform="rotate(-70 8.4 14.8)" />
        <ellipse cx="7.4" cy="11.6" rx="1.25" ry="2.5" transform="rotate(-85 7.4 11.6)" />
        <ellipse cx="7.4" cy="8.4" rx="1.25" ry="2.5" transform="rotate(-100 7.4 8.4)" />
        <ellipse cx="8.4" cy="5.4" rx="1.25" ry="2.5" transform="rotate(-120 8.4 5.4)" />
        <ellipse cx="10.2" cy="3.0" rx="1.25" ry="2.5" transform="rotate(-140 10.2 3.0)" />
        <ellipse cx="12.6" cy="16.2" rx="1.25" ry="2.5" transform="rotate(20 12.6 16.2)" />
        <ellipse cx="10.8" cy="13.4" rx="1.25" ry="2.5" transform="rotate(10 10.8 13.4)" />
        <ellipse cx="10.0" cy="10.2" rx="1.25" ry="2.5" transform="rotate(0 10.0 10.2)" />
        <ellipse cx="10.3" cy="7.0" rx="1.25" ry="2.5" transform="rotate(-15 10.3 7.0)" />
      </g>
    </g>
  ),
  house: (
    <g {...stroke} strokeWidth={1.7}>
      <path d="M3.5 11 12 4l8.5 7" />
      <path d="M5.8 9.6V20h12.4V9.6" />
      <path d="M10 20v-5.5h4V20" />
    </g>
  ),
  power: (
    <g {...stroke} strokeWidth={2}>
      <path d="M12 3v8" />
      <path d="M7 6a8 8 0 1 0 10 0" />
    </g>
  ),
  "tray.and.arrow.down": (
    <g {...stroke} strokeWidth={1.7}>
      <path d="M12 3v10M8 9.5l4 4 4-4" />
      <path d="M3.5 14v4.5a2 2 0 0 0 2 2h13a2 2 0 0 0 2-2V14h-5a3.5 3.5 0 0 1-7 0Z" />
    </g>
  ),
  "sun.max.fill": (
    <g>
      <circle cx="12" cy="12" r="4.6" fill="currentColor" />
      <g {...stroke} strokeWidth={2}>
        <path d="M12 2v2.5M12 19.5V22M2 12h2.5M19.5 12H22M4.9 4.9l1.8 1.8M17.3 17.3l1.8 1.8M4.9 19.1l1.8-1.8M17.3 6.7l1.8-1.8" />
      </g>
    </g>
  ),
  "sunrise.fill": (
    <g>
      <path d="M6.5 16a5.5 5.5 0 0 1 11 0Z" fill="currentColor" />
      <g {...stroke} strokeWidth={1.9}>
        <path d="M2.5 19.5h19M12 3v4M9.5 5 12 2.8 14.5 5M3.5 13h2M18.5 13h2M5.6 7.6l1.4 1.4M18.4 7.6 17 9" />
      </g>
    </g>
  ),
  "sunset.fill": (
    <g>
      <path d="M6.5 16a5.5 5.5 0 0 1 11 0Z" fill="currentColor" />
      <g {...stroke} strokeWidth={1.9}>
        <path d="M2.5 19.5h19M12 2.5v4.2M9.5 4.6 12 6.8l2.5-2.2M3.5 13h2M18.5 13h2M5.6 7.6l1.4 1.4M18.4 7.6 17 9" />
      </g>
    </g>
  ),
  "moon.stars.fill": (
    <g fill="currentColor">
      <path d="M13.5 3.2A8.8 8.8 0 1 0 20.8 15 7 7 0 0 1 13.5 3.2Z" />
      <path d="m18 3 .7 1.6 1.6.7-1.6.7L18 7.6l-.7-1.6-1.6-.7 1.6-.7ZM21 9l.5 1 1 .5-1 .5-.5 1-.5-1-1-.5 1-.5Z" />
    </g>
  ),
  "camera.macro": (
    <g>
      <circle cx="12" cy="9.5" r="2.4" fill="currentColor" />
      <g fill="currentColor">
        <ellipse cx="12" cy="4.6" rx="2" ry="2.5" />
        <ellipse cx="12" cy="14.4" rx="2" ry="2.5" />
        <ellipse cx="7.1" cy="9.5" rx="2.5" ry="2" />
        <ellipse cx="16.9" cy="9.5" rx="2.5" ry="2" />
      </g>
      <path d="M12 15v6.5M12 19c-2.6 0-4-1.1-4.6-2.8 2.1-.2 3.9.5 4.6 2.8Z" {...stroke} strokeWidth={1.7} />
    </g>
  ),
  "party.popper.fill": (
    <g>
      <path d="M3 21 8.2 7.6l8.2 8.2Z" fill="currentColor" />
      <path d="M13 3.5c.4 1.6-.2 2.8-1.6 3.6M20.5 11c-1.6-.4-2.8.2-3.6 1.6M17 4.5l-2.2 2.2" {...stroke} strokeWidth={1.8} />
      <circle cx="19.5" cy="4.5" r="1.3" fill="currentColor" />
      <circle cx="16" cy="9" r="1" fill="currentColor" />
    </g>
  ),
  "leaf.fill": (
    <g>
      <path d="M5 19C5 10 10 5 20 4c0 10-5 15-14 15Z" fill="currentColor" />
      <path d="M4.5 20.5 12 13" {...stroke} strokeWidth={1.8} />
    </g>
  ),
  snowflake: (
    <g {...stroke} strokeWidth={1.9}>
      <path d="M12 2.5v19M3.8 7.25l16.4 9.5M3.8 16.75l16.4-9.5" />
      <path d="m9.5 4.2 2.5 2 2.5-2M9.5 19.8l2.5-2 2.5 2" />
    </g>
  ),
  eye: (
    <>
      <path d="M2 12s3.6-6.5 10-6.5S22 12 22 12s-3.6 6.5-10 6.5S2 12 2 12Z" {...stroke} strokeWidth={2} />
      <circle cx="12" cy="12" r="3" fill="currentColor" />
    </>
  ),
  clock: (
    <g {...stroke} strokeWidth={2.4}>
      <circle cx="12" cy="12" r="9" />
      <path d="M12 7v5.5l3.5 2" />
    </g>
  ),
  "arrow.right": (
    <g {...stroke} strokeWidth={2.6}>
      <path d="M4 12h15" />
      <path d="m13 6 6 6-6 6" />
    </g>
  ),
  "exclamationmark.triangle.fill": (
    <g>
      <path d="M10.3 3.6a2 2 0 0 1 3.4 0l8 13.8A2 2 0 0 1 20 20.4H4a2 2 0 0 1-1.7-3l8-13.8Z" fill="currentColor" />
      <path d="M12 9v4.5" stroke="var(--cb-icon-cutout, #8a2a1a)" strokeWidth={2.4} strokeLinecap="round" />
      <circle cx="12" cy="17" r="1.3" fill="var(--cb-icon-cutout, #8a2a1a)" />
    </g>
  ),
  "arrow.up.right": arrow(0),
  "arrow.down.right": arrow(90),
  "arrow.down.left": arrow(180),
  "arrow.up.left": arrow(270),
  "person.fill": (
    <g fill="currentColor">
      <circle cx="12" cy="7" r="4.6" />
      <path d="M3.5 21c0-5 3.8-8 8.5-8s8.5 3 8.5 8Z" />
    </g>
  ),
  "arrow.uturn.backward": <path d="M8.5 4.5 4 9l4.5 4.5M4 9h10a5.5 5.5 0 0 1 0 11h-3" {...stroke} strokeWidth={2.2} />,
  "chevron.down": <path d="m6 9 6 6 6-6" {...stroke} strokeWidth={2.4} />,
  "chevron.right": <path d="m9 6 6 6-6 6" {...stroke} strokeWidth={2.4} />,
  "chevron.up": <path d="m6 15 6-6 6 6" {...stroke} strokeWidth={2.4} />,
  "trophy.fill": (
    <g fill="currentColor">
      <path d="M7 3h10v6.5a5 5 0 0 1-10 0Z" />
      <path d="M7 5H3.5v1.5A3.5 3.5 0 0 0 7 10M17 5h3.5v1.5A3.5 3.5 0 0 1 17 10" fill="none" stroke="currentColor" strokeWidth="1.8" />
      <path d="M10.6 14.2h2.8v3.3h-2.8Z" />
      <rect x="7.5" y="17.5" width="9" height="3" rx="1" />
    </g>
  ),
  "chart.xyaxis.line": (
    <g {...stroke} strokeWidth={1.8}>
      <path d="M3.5 3.5v17h17" />
      <path d="m7.5 15 3.6-4.6 3 2.6 5-6.6" />
    </g>
  ),
  "map.fill": (
    <g fill="currentColor">
      <path d="M2.5 5.8 8.3 3.5v14.7l-5.8 2.3Z" />
      <path d="m9.7 3.5 4.6 2.3v14.7l-4.6-2.3Z" opacity="0.7" />
      <path d="m15.7 5.8 5.8-2.3v14.7l-5.8 2.3Z" />
    </g>
  ),
  map: (
    <g {...stroke} strokeWidth={1.6}>
      <path d="M2.8 6 9 3.5l6 2.5 6.2-2.5v14.5L15 20.5 9 18l-6.2 2.5Z" />
      <path d="M9 3.5V18M15 6v14.5" />
    </g>
  ),
  plus: (
    <g {...stroke} strokeWidth={2.4}>
      <path d="M12 5v14M5 12h14" />
    </g>
  ),
  "road.lanes": (
    <path d="M8 3 4 21M16 3l4 18M12 4v3M12 10.5v3M12 17v3" fill="none" stroke="currentColor" strokeWidth="2.2" strokeLinecap="round" />
  ),
  "ferry.fill": (
    <g fill="currentColor">
      <path d="M9 4h6v3H9Z" />
      <path d="M5.5 8h13l-.8 6H6.3Z" />
      <path d="M2.5 15h19l-2.2 3.4c-.3.4-.7.6-1.2.6H5.9c-.5 0-.9-.2-1.2-.6Z" />
      <path d="M2 21c1.7 0 1.7-1 3.3-1s1.7 1 3.4 1 1.6-1 3.3-1 1.7 1 3.3 1 1.7-1 3.4-1 1.6 1 3.3 1" fill="none" stroke="currentColor" strokeWidth="1.3" />
    </g>
  ),
  "hammer.fill": (
    <g fill="currentColor">
      <path d="M13.6 3.2 20.8 8l-2.3 2.6-2.4-1.6-8.9 10.2a2 2 0 0 1-3-2.7l8.9-10-1.2-1.6Z" />
    </g>
  ),
};

/** Every symbol `Icon` draws. */
export const iconNames = Object.keys(glyphs) as IconName[];

/** An SF Symbol from the app, as an inline SVG that takes the text color. */
export function Icon({ name, size = 17, color, label, style }: IconProps) {
  return (
    <svg
      viewBox="0 0 24 24"
      width={size}
      height={size}
      role={label ? "img" : undefined}
      aria-label={label}
      aria-hidden={label ? undefined : true}
      style={{ display: "inline-block", flex: "none", verticalAlign: "-0.15em", color, ...style }}
    >
      {glyphs[name]}
    </svg>
  );
}
