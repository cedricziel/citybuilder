## Context

`hideFirstSteps()` sets `isFirstStepsDismissed`, which lasts for the session and is also set when all steps are met. `FirstStepsCardView` draws the card and the capsule; `layout.collapsesFirstSteps` allows the capsule on narrow or short screens only. `GuideCard` lets the sailing steps use the same view; `hideGuideCard()` closes whichever shows. `HUDMenu` lists the menus: one by one on a wide screen, under ••• on a phone. The minimap's entry already reads "Show Minimap" or "Hide Minimap".

## Goals / Non-Goals

**Goals:** one tap never loses the guide; a player who doesn't want it can hide it; it always comes back from one place.

**Non-Goals:** new steps, a reset of met steps, a change of the capsule's look.

## Decisions

### D1: The arrow folds, everywhere (option A)

The button in the card's corner folds the card. An arrow, not an X, because an X promises that something goes away. The capsule and the card's fold gesture stay as they are. iPad, Mac and Apple TV get the capsule too; there the card starts open, as today.

The capsule is seen to take the card: the card shrinks and fades toward the capsule's place. It uses `PanelMotion` as it is, the 0.3-second spring and the 0.15-second fade under Reduce Motion, so there is no new motion style. It runs at every fold, not only the first: no state to keep, and the card never just disappears. The scale's anchor is the capsule's place in the layout, which differs between phone and wide screens.

- *Option B: the X hides, and a banner says where the guide went.* The banner is read once, and the guide is still gone. Rejected.
- *Option C: the X asks "Hide" or "Keep it small".* A question for something that is easy to undo. Rejected.

### D2: Show and hide in the menu

`HUDMenu` gets `.firstSteps`, placed after the minimap, shown while a guide has open steps and the game isn't over. "Show First Steps" opens the card. A chapter with its own goals panel has no entry, as it has no guide.

Hidden is a device setting beside the others, not part of a save: a player who knows the game doesn't want the guide in the next town either. It hides the capsule as well. The launch flag of the UI tests, which calls `hideFirstSteps()`, keeps working for the session only and doesn't write the setting.

### D3: Met and hidden are two states

`isFirstStepsDismissed` splits into "hidden" (D2) and "done" (all steps met in this session). Done removes the guide and the menu's entry.

### D4: The banner at the end

When the last step is met while the guide shows, or shows as its capsule, a session banner reads "First steps done". A save that already meets all steps when it loads shows no banner, and neither does a hidden guide.

### D5: The sailing steps

The arrow folds "Set sail" into its capsule. "Hide First Steps" reads "Hide Set Sail" while that card is up, and closes it as its X does today; First steps then takes its place again, if it has open steps and isn't hidden. The sailing steps come back the way they do today.

### D6: Texts

| Key | English | German |
|---|---|---|
| `hud.showFirstSteps` | Show First Steps | Erste Schritte zeigen |
| `hud.hideFirstSteps` | Hide First Steps | Erste Schritte ausblenden |
| `hud.hideSailing` | Hide Set Sail | Segel setzen ausblenden |
| `firstSteps.done.title` | First steps done | Erste Schritte geschafft |
| `firstSteps.done.text` | You know the basics. "Orders" in the menu has your next goals. | Du kennst die Grundlagen. Unter „Aufträge" im Menü findest du die nächsten Ziele. |

`firstSteps.collapse` ("Collapse", "Einklappen") names the arrow for VoiceOver. `firstSteps.hide` and `sailing.card.hide` go.

### D7: The Mac's bar at 1000 points

The menu entry is one more button in the iPad's and Mac's bar. In a Mac window 1000 points wide the bar then no longer holds every button, so More takes the last ones until the steps are done. "A wider Mac window folds nothing" says so; 1200 and 1440 points still fold nothing.

## Determinism

Session and settings state only. CityCore stays untouched and framework-free.

## Risks / Trade-offs

- [A player who wants the guide gone needs two taps] → once, and for all towns.
- [An experienced player on a new device sees it again] → as today, and the capsule is small.
- [The menu gets longer on a phone] → one line, and it leaves when the steps are done.
