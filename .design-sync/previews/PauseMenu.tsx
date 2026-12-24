import { PauseMenu, defaultPauseActions } from "@citybuilder/ui";

export const iOS = () => <PauseMenu width={390} />;

export const Saved = () => <PauseMenu width={390} status="Game saved." />;

export const Autosaved = () => <PauseMenu width={390} autosaved="Autosaved 2 minutes ago" />;

export const Mac = () => (
  <PauseMenu width={390} actions={[...defaultPauseActions, { label: "Quit", icon: "power", destructive: true }]} />
);

export const UnsavedQuit = () => <PauseMenu width={390} unsavedQuit />;
