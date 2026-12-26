import { UndoHold, WorldBackdrop } from "@citybuilder/ui";

export const AfterPlacing = () => (
  <WorldBackdrop width={960} height={260} zoom={2}>
    <div style={{ padding: 16, display: "flex", flexDirection: "column", alignItems: "center", gap: 12 }}>
      <UndoHold title="House placed · $50" />
      <UndoHold title="Road built · 7 tiles · $35" progress={0.65} />
      <UndoHold title="House will be removed when you resume" waiting />
    </div>
  </WorldBackdrop>
);
