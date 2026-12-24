import { PauseMenu, defaultPauseActions } from "@citybuilder/ui";

export const iOS = () => <PauseMenu width={390} />;

export const Saved = () => <PauseMenu width={390} status="Game saved." />;

export const Autosaved = () => <PauseMenu width={390} autosaved="Autosaved 2 minutes ago" />;

export const Mac = () => (
  <PauseMenu width={390} actions={[...defaultPauseActions, { label: "Quit", icon: "power", destructive: true }]} />
);

// The test town is never saved.
export const TestTown = () => (
  <PauseMenu width={390} actions={defaultPauseActions.filter((action) => action.label !== "Save Game")} />
);

export const UnsavedQuit = () => <PauseMenu width={390} unsavedQuit />;
