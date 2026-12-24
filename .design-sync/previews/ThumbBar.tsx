import { ThumbBar, WorldBackdrop } from "@citybuilder/ui";

export const Dock = () => (
  <WorldBackdrop width={390} height={230} zoom={2}>
    <div style={{ position: "absolute", left: 8, right: 8, bottom: 8, display: "flex", flexDirection: "column", gap: 12 }}>
      <ThumbBar />
      <ThumbBar active="Road" speed={2} />
      <ThumbBar building active="Town" paused />
    </div>
  </WorldBackdrop>
);

export const Rail = () => (
  <WorldBackdrop width={240} height={360} zoom={2}>
    <div style={{ position: "absolute", left: 8, top: 16, display: "flex", gap: 24 }}>
      <ThumbBar placement="rail" active="Stocks" />
      <ThumbBar placement="rail" building active="Gather" />
    </div>
  </WorldBackdrop>
);
