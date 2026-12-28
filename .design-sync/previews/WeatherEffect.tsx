import { WeatherEffect, WorldBackdrop } from "@citybuilder/ui";

export const Snow = () => <WorldBackdrop width={560} height={360} season="winter" weather="snow" />;

export const Rain = () => <WorldBackdrop width={560} height={360} season="autumn" weather="rain" />;

export const CoastFog = () => <WorldBackdrop width={560} height={360} weather="fog" />;

/** Reduce Motion: the cooler light alone. */
export const LightOnly = () => (
  <div style={{ position: "relative", width: 560, height: 360 }}>
    <WorldBackdrop width={560} height={360} season="winter" />
    <WeatherEffect kind="snow" animate={false} />
  </div>
);
