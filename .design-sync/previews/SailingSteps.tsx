import { SailingSteps, WorldBackdrop, defaultSailingSteps } from "@citybuilder/ui";

const OnMap = ({ children, h = 340 }: { children: React.ReactNode; h?: number }) => (
  <WorldBackdrop width={460} height={h} zoom={2}>
    <div style={{ position: "absolute", top: 16, right: 16 }}>{children}</div>
  </WorldBackdrop>
);

export const JustStarted = () => (
  <OnMap>
    <SailingSteps />
  </OnMap>
);

export const BuiltAtHomeFirst = () => (
  <OnMap>
    <SailingSteps steps={defaultSailingSteps.map((step, index) => ({ ...step, met: index === 2 }))} />
  </OnMap>
);

export const CollapsedCapsule = () => (
  <OnMap h={80}>
    <SailingSteps collapsed steps={defaultSailingSteps.map((step, index) => ({ ...step, met: index === 0 }))} />
  </OnMap>
);
