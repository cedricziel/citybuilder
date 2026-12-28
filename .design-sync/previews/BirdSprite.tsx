import { BirdSprite, type BirdHeading } from "@citybuilder/ui";

const headings: BirdHeading[] = ["e", "ne", "n", "nw", "w", "sw", "s", "se"];

const Flight = ({ kind }: { kind: "rook" | "gull" }) => (
  <div style={{ display: "flex", gap: 24, padding: "0 48px 96px 0" }}>
    {headings.map((heading) => (
      <div key={heading} style={{ display: "flex", flexDirection: "column", alignItems: "center", gap: 72 }}>
        <BirdSprite kind={kind} heading={heading} scale={2} />
        <span className="cb-caption2 cb-mono cb-secondary">{heading}</span>
      </div>
    ))}
  </div>
);

export const Rooks = () => <Flight kind="rook" />;

export const Gulls = () => <Flight kind="gull" />;
