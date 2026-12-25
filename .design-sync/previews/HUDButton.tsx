import { HUDButton, HUDButtonCluster, HUDMenuButtons, WorldBackdrop } from "@citybuilder/ui";

export const MenuButtons = () => (
  <WorldBackdrop width={400} height={80} zoom={2}>
    <div style={{ padding: 16, display: "flex", justifyContent: "flex-end" }}>
      <HUDMenuButtons standings routes />
    </div>
  </WorldBackdrop>
);

// A 900 point Mac window in a chapter: what does not fit beside the status pill is in More.
export const NarrowMacWindow = () => (
  <WorldBackdrop width={400} height={80} zoom={2}>
    <div style={{ padding: 16, display: "flex", justifyContent: "flex-end" }}>
      <HUDMenuButtons standings routes settings={false} places={5} />
    </div>
  </WorldBackdrop>
);

export const Cluster = () => (
  <WorldBackdrop width={200} height={120} zoom={2}>
    <div style={{ padding: 16, display: "flex", justifyContent: "flex-end" }}>
      <HUDButtonCluster />
    </div>
  </WorldBackdrop>
);

export const Sandbox = () => (
  <WorldBackdrop width={200} height={120} zoom={2}>
    <div style={{ padding: 16, display: "flex", justifyContent: "flex-end" }}>
      <HUDButtonCluster showGoals={false} />
    </div>
  </WorldBackdrop>
);

export const Single = () => (
  <WorldBackdrop width={200} height={80} zoom={2}>
    <div style={{ padding: 16 }}>
      <HUDButton icon="book.fill" label="Research" />
    </div>
  </WorldBackdrop>
);
