# Break objects

[Cutting](../engine/shatter.blood) · [Breaking](../engine/shatter_live.blood) · [Example](../examples/consumer/prism/rubble.blood) · [Check](../bench/rubble.blood)

`rakt.shatter` cuts a closed mesh into convex pieces and lets them fall and collide in the [physics world](physics.md). Use [rakt.fracture](fracture.md) when you only need to know which parts of a building still stand.

![A wall hit twice and an arch that collapses](evidence/rubble.png)

Red and dark blue are the inner surfaces made by the cut. These are CPU inspection views.

## Cook the pieces

```blood
let .Ok(recipe) = rakt.shatter.cook(mesh.view_of(),.{seed:11,cells:140}) else { return .None }
```

The mesh must be closed, with faces looking outward. It may have notches and openings. `cook` first divides it into convex parts along its own faces, then cuts those with a seeded pattern. `focus` and `near` make smaller pieces around one spot.

A `Recipe` lists pieces, their faces and the bonds between neighbours. `outer` faces lie on the original surface, so give the others an inside material. The same mesh and seed always give the same piece numbers. Cook ahead of time and save the recipe.

## Break them

1. `place` stands the object up in the physics world. Pieces inside an `Anchor` box never fall by themselves. Piece `i` is always body `base + i`.
2. `strike` weakens bonds near a point. Everything that has lost its way to an anchor comes loose, takes over the object's own motion and shares the hit. Pass zero motion for something that stands still.
3. Call `tidy` once per tick. It takes away pieces that have slept for `rest` ticks. Over the `loose` budget, it takes sleeping pieces first and then the oldest.
4. `tally` gives the mass that is held, loose, gone or dust. The parts always add up.

To restore a game, `place` the same recipes in the same order, restore the physics snapshot and decode the saved `Object`s.

This also adds `rakt.physics.change` and `rakt.physics.remove`. Both keep the solver's memory of other contacts, so nearby piles stay calm.

## Check it

The **Breaking objects** row in the [shared suite](benchmarks.md) breaks a 6 by 2.6 m wall in two places and an arch at both legs, over eight seconds. In an exported SDK:

```sh
blood run rubblecheck.main --release
```

| Measured | Result |
| --- | ---: |
| Pieces, all sealed | 140 in the wall, 35 in the arch |
| Volume compared with the mesh | equal within 0.0000001% |
| Freed by each hit | 18, 21 and 31 |
| Mass error, worst tick | below 0.000001 kg of 15,998 kg |
| Restored in the middle | identical end |
| Cooking both | 9 ms |
| Physics tick, p50 / p95 / worst | 4.4 / 7.7 / 10.4 ms |

Times are from one core of a shared Linux x86-64 virtual machine at 120 ticks a second. The worst tick is the one that breaks the arch. A 60 Hz frame needs two ticks, so this much rubble does not fit in a frame on that machine.

The exact shape test now skips pairs that a box or a few corners prove apart. This scene went from 12.7 to 4.4 ms a tick, with the same final state to the last bit.

## Limits

- Freed pieces fall one by one, even when unbroken bonds join them.
- Objects break only when struck. Weight and falling debris do not break bonds.
- An object that is still whole does not move by itself.
- Fixed pieces are separate bodies. Very fine cuts cost memory even before they break.
