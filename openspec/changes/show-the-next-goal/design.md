## Context

The guide's place holds one card: "Set sail" if it is open, else First steps (`GuideCard`). A house of citizens moves up when it is full and its store has held every good merchants need for 120 ticks. The house's card lists them in its line "Next: Merchants need …". The next age opens with a research that needs a number of residents of a tier. Merchants are called Patricians in the Mediterranean culture and Scholars in the East Asian one.

## Goals / Non-Goals

**Goals:** a player who finished First steps always sees one next goal, and how to get there. Someone who loads an old town sees where that town stands.

**Non-Goals:** a quest log, several goals at once, rewards, new rules for moving up.

## Options on the canvas

- **A, chosen:** the goal takes the guide's place as a card that folds, like First steps.
- **B:** a line at the bottom of the screen. Rejected: it has no room for the way to a good.
- **C:** only a better house card. Rejected: the newcomer never opened it for this.

## Decisions

### D1: One place, one card

Order: "Set sail", then First steps, then the next goal. The goal card shows as soon as every First step is done, in free games. It folds to a capsule with name and count, and it hides from the More menu, with the same device setting as First steps: a player who hid the guide keeps it hidden.

It does not show in chapters, or in scenarios with goals of their own.

### D2: Which goal

1. **Merchants**, while the town has none and never had any in the kept seasons, and every good they need can be made or bought in the current age or one research away in it.
2. **The next age**, otherwise: the residents its research needs, and the research itself.
3. **None** in the last age. The card leaves.

So a start in antiquity shows the next age first when a good is still out of reach.

A good is within reach when its chain needs only research of the current age or an earlier one, however many steps, and none that opens an age. So a medieval town without Mining sees the merchants, with both researches in the tools row (D7).

CityCore answers D2 to D5 from the world in one read-only query, `World.nextGoal()`; CityUI holds the ticks for the session and decides where the card shows (D1).

### D3: The rows of "Merchants"

The rows come from the same list as the house's "Next" line, plus food, which merchants need as citizens do. A good the town already has is ticked. Goods the culture replaces follow the culture. Rows keep the order of the table below, and planks and other goods citizens already need stay out.

A tap leads to the first thing that is missing:

1. A research is missing: the research screen, at that technology.
2. A building of the chain is missing: the build tray, at that building.
3. All are there, and one has a problem: the map goes to that building and opens its card.
4. All work: the card of the last building in the chain.

The luxury row opens "Set sail" in island games. Food opens the tray at the farm. The part "Research …" leaves the row's text once it is done.

### D4: When a row is ticked

- **A good:** a store of the town holds it now, or a kept season shows it in the stores or used by houses.
- **Food all year round:** a kept winter ended with food in the stores and no fewer residents than the autumn before.
- **Residents and research of an age:** as the world says now.

Within a session a tick stays, so the card does not flicker when a store runs empty for a moment. With every row ticked, the line under the title says that a full house moves up soon.

A tick says "your town knows how", not "there is enough". The house's card still says what is missing at this moment.

*Refined from the canvas:* it said that food is ticked after a winter with "no house short of food". The save does not keep that. It keeps residents and stores of each season, which say the same thing to the player.

### D5: Old saves

The save changes in nothing, and older games load it as before. On loading:

- Ticks are read from the world and the last 40 seasons (10 years). A town that baked bread 3 years ago has the row ticked at once.
- A good made more than 10 years ago and never since is open again. That is right: the town no longer has it.
- A town with merchants, now or in a kept season, skips to the next age. It never gets the note for its first merchants.
- A save without statistics, from before they existed, ticks what the stores hold now. Food is ticked after the next winter.
- A town in the last age sees no card.
- Loading shows no note and no "First steps done" banner. Both come only from something that happens while playing.
- Whoever hid First steps in the past sees no card, and finds "Show Next Goal" in the menu.

### D6: The first merchants

When the first house moves up to merchants while playing, a note card says so and leads to the house. It uses the queue of `SailingNotes`. Then the goal card changes to the next age.

### D7: Texts

| Key | English | German |
|---|---|---|
| `goal.title` | Next goal: %@ | Nächstes Ziel: %@ |
| `goal.tier.sub` | They pay twice the tax of citizens. A full house moves up once your town has all of this. | Sie zahlen doppelt so viel Steuern wie Bürger. Ein volles Haus steigt auf, sobald deine Stadt all das hat. |
| `goal.tier.ready` | Everything is there. A full house moves up soon. | Alles ist da. Bald steigt ein volles Haus auf. |
| `goal.food` | Food all year round | Nahrung das ganze Jahr |
| `goal.food.why` | A farm feeds about 5 people, in winter 2 or 3. | Ein Hof ernährt etwa 5 Leute, im Winter 2 bis 3. |
| `goal.bread` | Bake bread | Backe Brot |
| `goal.bread.why` | Grain farm, quern house and bakery. | Getreidehof, Handmühle und Bäckerei. |
| `goal.cloth` | Weave cloth | Webe Tuch |
| `goal.cloth.why.research` | Research Weaving, then sheep farm and weaver. | Erforsche Webkunst, dann Schäferei und Weberei. |
| `goal.cloth.why` | Sheep farm and weaver. | Schäferei und Weberei. |
| `goal.luxury.beer` | Brew beer | Braue Bier |
| `goal.luxury.wine` | Make wine | Keltere Wein |
| `goal.luxury.coffee` | Roast coffee | Röste Kaffee |
| `goal.luxury.tea` | Make tea | Bereite Tee zu |
| `goal.luxury.beer.why` | Hop garden and brewery. | Hopfengarten und Brauerei. |
| `goal.luxury.wine.why` | Vineyard and winery. | Weinberg und Kelterei. |
| `goal.luxury.coffee.why` | Coffee grove and roastery. | Kaffeehain und Rösterei. |
| `goal.luxury.tea.why` | Tea garden and tea house. | Teegarten und Teehaus. |
| `goal.luxury.beer.why.away` | Hop gardens on the other island, shipped home. | Hopfengärten auf der anderen Insel, per Schiff geholt. |
| `goal.luxury.wine.why.away` | Vineyards on the other island, shipped home. | Weinberge auf der anderen Insel, per Schiff geholt. |
| `goal.luxury.coffee.why.away` | Coffee groves on the other island, shipped home. | Kaffeehaine auf der anderen Insel, per Schiff geholt. |
| `goal.luxury.tea.why.away` | Tea gardens on the other island, shipped home. | Teegärten auf der anderen Insel, per Schiff geholt. |
| `goal.tools` | Make tools | Stelle Werkzeug her |
| `goal.tools.why.research` | Research Mining and Metallurgy. Then mine, charcoal burner, smelter and toolsmith. | Erforsche Bergbau und Metallkunde. Dann Bergwerk, Köhlerei, Schmelzhütte und Schmiede. |
| `goal.tools.why.metallurgy` | Research Metallurgy. Then mine, charcoal burner, smelter and toolsmith. | Erforsche Metallkunde. Dann Bergwerk, Köhlerei, Schmelzhütte und Schmiede. |
| `goal.tools.why` | Mine, charcoal burner, smelter and toolsmith. | Bergwerk, Köhlerei, Schmelzhütte und Schmiede. |
| `goal.age.residents` | %1$lld %2$@: you have %3$lld | %1$lld %2$@: du hast %3$lld |
| `goal.age.research` | Research %@ | Erforsche: %@ |
| `note.merchants.title` | Your first %@ | Deine ersten %@ |
| `note.merchants.text` | This family has everything it wished for. With 20 merchants you can research Printing Press, and the Renaissance begins. | Diese Familie hat alles, was sie sich gewünscht hat. Mit 20 Kaufleuten kannst du den Buchdruck erforschen: Dann beginnt die Renaissance. |
| `note.merchants.button` | Go to the house | Zum Haus |
| `goal.show` / `goal.hide` | Show Next Goal / Hide Next Goal | Nächstes Ziel zeigen / ausblenden |
| `goal.title.age.medieval` | Next goal: The Middle Ages | Nächstes Ziel: das Mittelalter |
| `goal.title.age.renaissance` | Next goal: The Renaissance | Nächstes Ziel: die Renaissance |
| `goal.title.age.industrial` | Next goal: The Industrial Age | Nächstes Ziel: das Industriezeitalter |
| `goal.title.age.modern` | Next goal: The Modern Age | Nächstes Ziel: die Moderne |
| `goal.progress` | %1$@ %2$lld/%3$lld | %1$@ %2$lld/%3$lld |
| `goal.a11y.collapsed` | Next goal %1$@, %2$lld of %3$lld done | Nächstes Ziel %1$@, %2$lld von %3$lld erledigt |
| `goal.bread.why.windmill` | Grain farm, windmill and bakery. | Getreidehof, Windmühle und Bäckerei. |
| `goal.why.first` | Research %1$@ first. %2$@ | Erforsche zuerst %1$@. %2$@ |
| `firstSteps.done.text.goal` | You know the basics. Your next goal is up here. | Du kennst die Grundlagen. Dein nächstes Ziel steht hier oben. |

The luxury row names its garden and workshop (`goal.luxury.*.why`). In island games the crop does not grow at home, so the line says it is shipped home (`goal.luxury.*.why.away`). `goal.why.first` puts a research still to do in front of a line that has no wording of its own for it. The note's sentence exists once per name of the tier, because German needs "Mit 20 Kaufleuten / Patriziern / Gelehrten". The number is a placeholder that comes from the research.

Outside island games, and while a building of the culture has another name, the names in the second lines come from the building's own name.

## Determinism

The card reads the world and changes nothing.

## Risks / Trade-offs

- [The card covers the map on a small iPhone] → it folds, and it starts folded where First steps does.
- [A town ticks all rows and nobody moves up, because no house is full or no single store holds all goods] → the ready line says "a full house", and the house's card names what its own store lacks.
- [A long list feels like homework] → at most 5 rows, one goal at a time.
