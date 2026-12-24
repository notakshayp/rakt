# Forest growth and fire

[Public API](../engine/forest.blood) · [Independent route](../examples/consumer/prism/understory.blood) · [Checks](../bench/seasons.blood)

## Compare two seasons

Run `blood run rakt.bench` with Blood 0.0.19, or run `blood run prism.understory` in a [fresh export](visibility.md). The game owns a one-hectare block with 20 × 20 sites on five-metre centres. It supplies two species with different rates, dormancy and competition. The weather, ignition and short logging operation come from the game. Use a fresh directory per run to avoid overwriting a checkpoint.

Both trials ignite site 210 at tick 2 and cut site 3 at tick 6. The dry trial gets 40 dry ticks followed by 50 rainy ones. The wet trial receives rain throughout. Fire spreads to at most nine extra sites per tick, plus any explicit ignition. The expected results below come from a separate integer model of this fixture. The suite checks the measured census and ordered event stream.

| Measurement | Dry first | Wet throughout |
| --- | ---: | ---: |
| Burnt area at tick 40 | 8,225 m² | 25 m² |
| Burnt area at tick 90 | 8,350 m² | 25 m² |
| Original plants still alive | 65 | 398 |
| Burnt sites back at maturity | 324 | 1 |
| Stage transitions | 1,670 | 40 |
| Most simultaneous fires | 27 | 1 |

The game times 90 simulation steps per hectare. It excludes setup, disk I/O, event validation and the independent replay. The JSON also records the cost of 84 catch-up ticks in 12 batches, checkpoint bytes, collision changes and both censuses.

## Update a block

1. Supply a [material catalog](surfaces.md), a layout of at most 128 × 128 sites and up to 64 species. Each slot has one species, initial plant mass, local light, soil quality and moisture. The catalog is owned by the block. Species resolve a shared flammability record with local moisture.
2. Advance exactly one fixed tick with `step`. Growth multiplies the species rate by local sunlight, weather, soil, water and a canopy penalty. Mature neighbours cast shade. The update uses the previous tick for all four neighbour queries. A rotating scan order assigns the daily spread budget using a deterministic seed and tick. A directly lit plant burns even when soaked. Rain stops indirect spread by reducing material flammability. Flames last three ticks. Burnt and harvested sites rest before growing again.
3. Apply every `changes` entry to the game. Visual IDs 0–4 mean bare, shoot, sapling, adult and flame. Adult plants have a solid trunk. Navigation cost zero blocks adults and flames, 3 marks saplings, and 1 marks clear ground. `stage` reads a site's current state. The fixture reconciles its derived table against all 400 sites every tick.
4. Save the versioned block atomically. The snapshot pins layout, species, materials and site inputs. On reload, restore and replay recorded weather and disturbances with `catch_up` in chronological batches of at most 32 ticks and 65,536 site updates. Each batch returns every intermediate transition. The test restores a tick-6 checkpoint, samples visual state once every seven ticks and requires an identical final snapshot and event digest.

Sites at a block boundary have no implicit neighbours beyond it. Games should group interacting cells in the same simulation block. This is a deterministic gameplay model with integer time and local growth rules.
