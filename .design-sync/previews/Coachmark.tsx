import { Coachmark, WorldBackdrop } from "@citybuilder/ui";

export const FirstRun = () => (
  <WorldBackdrop width={480} height={110} zoom={2}>
    <div style={{ padding: 24, display: "flex", justifyContent: "center" }}>
      <Coachmark />
    </div>
  </WorldBackdrop>
);

export const Phone = () => (
  <WorldBackdrop width={390} height={110} zoom={2}>
    <div style={{ padding: 24, display: "flex", justifyContent: "center" }}>
      <Coachmark message="Tap Build and pick a house." />
    </div>
  </WorldBackdrop>
);

export const LargeText = () => (
  <WorldBackdrop width={375} height={170} zoom={2}>
    <div style={{ padding: 16, display: "flex", justifyContent: "center" }}>
      <Coachmark message="Tippe auf „Bauen“ und wähle ein Haus." action="Verstanden" stacked />
    </div>
  </WorldBackdrop>
);
