# Ground you can dig

[Ground](../engine/earth.blood) · [Example](../examples/consumer/prism/digging.blood) · [Check](../bench/digging.blood)

`rakt.earth` turns a height map into smooth ground that you can dig, tunnel, fill and paint. Drawing, contact, paths and plants all read the same ground.

![A meadow before and after digging, the view through the tunnel, and the detail levels](evidence/digging.png)

These are CPU views. The last one colours each piece by detail level: orange is finest and purple is coarsest.

## Use it

1. `open` a `Land` with heights, a cell size and materials. Untouched ground needs no extra memory.
2. `stroke` a rounded line with `Dig`, `Fill` or `Paint`. It returns a `Change`.
3. Rebuild only the pieces for which `touches` is true.

| Need | Call |
| --- | --- |
| Draw with detail near the eye | `cover` lists the pieces, and `build_piece` makes each mesh |
| Contact | `solid`, then `rakt.physics.mesh` once and `rakt.physics.remesh` after a change |
| Paths | `floors`, then `rakt.routes.patch` with one number per chunk |
| Plants | `rooted` is false when a plant has lost its ground |
| Aim a tool | `ray` finds the surface |
| Save | `save` with 0 for everything, or with an earlier revision for only newer chunks |
| Stream | `release` frees a saved chunk, and `load` brings it back |

Where a fine piece meets a coarse one, the fine piece uses the coarse piece's own points along the join. No skirts are necessary. `gaps` counts open edges, matching points by their exact bits.

Contact and drawing should use the same revision in the same tick. Path tiles can follow over the next few ticks.

## Check it

The **Digging ground** row in the [shared suite](benchmarks.md) digs through a ridge that is too steep to climb. In an exported SDK:

```sh
blood run digcheck.main --release
```

| Measured | Result |
| --- | ---: |
| Gaps across 106 pieces in three levels | 0 before and after |
| Path over the ridge | none before, 32.5 m through the tunnel after |
| Walk on the reloaded ground | arrived, inside the tunnel all the way |
| Contact compared with the stored ground, 820 rays | 3.5 mm on average, 68 mm at worst |
| A crate asleep over the crater | falls 1.6 m to the new floor |
| Plants removed, of 2,998 | 47, all of them where the ground changed |
| Chunks that differ after loading | 0 of 1,024 |
| Saved changes, 43 chunks | 53,907 bytes, 1,365 for the last stroke alone |
| One stroke with ground, contact and plants, p50 / worst | 6.3 / 8.5 ms |
| Path tiles | 2.8 to 3.6 ms at worst in a tick, finished within 9 ticks |

Times are from one core of a shared Linux x86-64 virtual machine.

## Limits

- Sharp edges come out rounded. Cells here are 25 cm, and thinner walls can vanish.
- Coarse pieces can miss small holes in the distance.
- Ground does not collapse on its own. Use [breaking objects](shatter.md) for loose pieces.
- Drawing these pieces with Metal is not done.
- A material changes at triangle edges. Blending belongs to the material shader.
