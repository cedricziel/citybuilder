import { UndoPill, WorldBackdrop } from "@citybuilder/ui";

export const AfterPlacing = () => (
  <WorldBackdrop width={402} height={264} zoom={2}>
    <div style={{ padding: 16, display: "flex", flexDirection: "column", alignItems: "center", gap: 10 }}>
      <UndoPill title="House placed · $50" />
      <UndoPill title="Road built · 7 tiles · $35" />
      <UndoPill title="House will be removed when you resume" waiting />
      <UndoPill title="Road built · 7 tiles · $35" compact />
    </div>
  </WorldBackdrop>
);
