import { RouteBanner, WorldBackdrop } from "@citybuilder/ui";

export const OnItsWay = () => (
  <WorldBackdrop width={460} height={220} zoom={2}>
    <div style={{ padding: 16 }}>
      <RouteBanner
        title="Hops are on their way"
        text="Your ship carries hops from Kelpwall to Ashford, again and again. First load home in about 20 seconds. To stop it, tap the port."
      />
    </div>
  </WorldBackdrop>
);

export const NothingSails = () => (
  <WorldBackdrop width={460} height={140} zoom={2}>
    <div style={{ padding: 16 }}>
      <RouteBanner title="Nothing sails yet" text="You have no ship yet." failed />
    </div>
  </WorldBackdrop>
);
