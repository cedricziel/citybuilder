import { RejectionBanner, WorldBackdrop } from "@citybuilder/ui";

export const Reasons = () => (
  <WorldBackdrop width={360} height={130} zoom={2}>
    <div style={{ padding: 16, display: "flex", flexDirection: "column", alignItems: "center", gap: 10 }}>
      <RejectionBanner message="Needs a road" />
      <RejectionBanner message="Not enough money" />
      <RejectionBanner message="Tile is occupied" />
    </div>
  </WorldBackdrop>
);

export const MoneyBack = () => (
  <WorldBackdrop width={360} height={100} zoom={2}>
    <div style={{ padding: 16, display: "flex", flexDirection: "column", alignItems: "center", gap: 10 }}>
      <RejectionBanner neutral message="Tree removed · $25 back" />
      <RejectionBanner neutral message="Baum entfernt · $25 zurück" />
    </div>
  </WorldBackdrop>
);
