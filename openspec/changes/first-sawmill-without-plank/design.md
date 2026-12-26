## Context

`BuildingCatalog.spec(for: kind).materialCost` is read by placement, by the waiting-site draw, by producers' carriers, by the statistics and by the UI. A waiver that holds for one building must reach all of them.

## Decisions

### D1: The building keeps what it was let off

`Building.waivedMaterials: [Good: Int]?` is set at placement, to `{planks: 1}` for a waived sawmill, and is nil for every other building. A nil value is not written, so no other building's save gains a key and there is no save version change. `Building.materialCost` is the catalog cost less the waiver, and every reader of a site's cost uses it. Before placement, `World.materialCost(of:for:)` answers what a new building of a kind would cost an owner.

- *Alternative: count the plank as delivered at placement.* No new field, but a finished sawmill would count a plank as used by construction that never existed.
- *Alternative: work it out later, "the oldest sawmill needs no plank".* Not fixed at placement: demolishing the first would finish a waiting second one on 4 wood.

### D2: Owns means standing or being built

A sawmill that burnt down is a ruin and does not count, and neither does a demolished one. So the next sawmill is waived again after a fire. This is the same trap later in the game, and it gives nothing away: no plank is ever credited and demolishing returns no materials.

## Risks / Trade-offs

- An older app that reads a save with the key ignores it. A first sawmill that was still waiting then waits for its plank too, as it would have before this change.
- Every bot game with a player places a first sawmill, so sweep numbers move. `tasks.md` records them before and after.
- The island game's "buys, delivery" script is fragile: $12 more at the start, the price of the plank it no longer buys, gives the old rule the same result as the new one, four of five seeds short of the Renaissance. The number to judge the rule by is not this script's.
- The pacing bot's one-island games on Easy and Normal shift with $12: the old rule with $12 more at the start gives the same 60 result lines as the new rule.
