## 1. Persistence
- [x] 1.1 `AutosaveCoordinator`, `AutosaveClock`, `AutosavePolicy`
- [x] 1.2 `SaveStore.autosave` with single backup; `load` falls back to it
- [x] 1.3 Atomic replace in `AtomicDiskWriter`
- [x] 1.4 Tests: coalescing, season, interval, finished games, backup fallback, failed write

## 2. UI and shells
- [x] 2.1 Session hooks, failure banner, pause-menu line, English and German strings
- [x] 2.2 `AutosaveHub` and the iOS, Mac and TV shells

## 2b. Review fixes
- [x] 2.3 One writer with tickets; newer versions never replaced
- [x] 2.4 The session's own ID; manual saves and leaving a game through the hub
- [x] 2.5 Season gap; older results ignored
- [x] 2.6 One Mac window that quits and saves; Apple TV autosave off; `-uiTestAutosave`
- [x] 2.7 `design/web` `PauseMenu` caption
- [x] 2.8 Save when the Mac window closes; a title screen ends a game left behind
- [x] 2.9 The shells' wiring in `CityShell`, under test
- [x] 2.10 Second review: unreadable saves, termination on iOS, clock set back, pending save at quit, lost towns

## 3. Verify
- [x] 3.1 `make lint`, `make l10n-check`, `openspec validate add-autosave --strict`
