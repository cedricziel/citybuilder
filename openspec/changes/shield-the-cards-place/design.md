## Context

`NoticeUnderGuide` lays out the card and the banner with `ViewThatFits`, which drops the card where both don't fit. The card publishes its bounds as `GuideCardBounds`.

## Decisions

- **The dead place stands behind the banner layout, not over the HUD.** Whatever is drawn above it, the banner first, takes its taps without any hole to cut out. An overlay like the placement bar's `spotShield` would have to subtract the banner's frame.
- **The card's bounds going away starts it.** `ViewThatFits` does not say which child it chose, and only the chosen child's preferences reach the parent.
- **Only a card that would be open counts.** Folding the card while a banner shows also removes its bounds, and then the player is aiming at the map.
- **Same 1 second and 12 points of reach as the placement bar** (`BarSpotShield`); a swallowed tap starts the wait again.

## Risks

- A tap meant for the map in the card's old place is lost for 1 second after the banner shows. That is the point of the change.
