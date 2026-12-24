import { PerfOverlay, WorldBackdrop } from "@citybuilder/ui";

export const Readings = () => (
  <WorldBackdrop width={480} height={80} zoom={2}>
    <div style={{ padding: 16, display: "flex", gap: 12 }}>
      <PerfOverlay averageMs={17} worstMs={24} tickMs={1.4} />
      <PerfOverlay averageMs={29} worstMs={118} slowFrames={37} tickMs={7.9} />
      <PerfOverlay />
    </div>
  </WorldBackdrop>
);
