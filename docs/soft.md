# Cloth, ropes and soft bodies

[Solver](../engine/flex_soft.blood) · [Example](../examples/consumer/prism/fabric.blood) · [Check](../bench/fabric.blood)

`rakt.flex.Soft` moves cloth, ropes and jelly-like solids with one solver. Cloth feels itself, and everything it is tied to feels the pull. Use the older [cape and ragdoll parts](flex.md) for cloth pinned to an animated skeleton.

![A cape folding beside a crate on a rope, and a soft block squeezing through a door](evidence/fabric.png)

These are CPU inspection views with flat colors.

## Make one

| Call | Makes |
| --- | --- |
| `sheet` | Cloth from a corner, two sides and a grid size. `bend` is how easily it folds. |
| `rope` | A rope of equal pieces |
| `jelly` | A soft box of small cells that keep their volume. `give` is how easily it squashes. |

You can also fill in a `Soft` yourself and pass it to `soft`.

1. Tie it to physics bodies with `Hook`s. The pull moves both.
2. Hold it with `Hold`s at points you move, such as hands or shoulder bones. Hold a few points together, because one tiny corner cannot carry a whole cape.
3. Call `tether` for a held point on straight ropes and flat cloth. It stops a light rope from stretching under a heavy load.
4. Call `flow` once per 120 Hz tick, just before the physics step. `steps` is the budget: more steps are stiffer and cost more.
5. Read `pulls` for the force on each hold and then each hook, in newtons. Use it to lean a character or to break a rope.

Make a particle's radius a little under half the cloth's grid spacing. Particles that are too small leave gaps that other cloth can pass through.

## Check it

The **Cloth, ropes and soft bodies** row in the [shared suite](benchmarks.md) runs all three for eight seconds. In an exported SDK:

```sh
blood run fabriccheck.main --release
```

| Measured | Result |
| --- | ---: |
| Places where the cape passes through itself | 0, looked for four times a second |
| Pull of the 0.9 kg cape on the hands | 8.81 N, 8.83 N expected |
| Largest cape stretch | 16%, for a moment while folding |
| Largest rope stretch with a 30 kg crate swinging | 1.4% |
| Soft block, 0.76 m across, in a 0.62 m door | fits, then returns to shape |
| Largest volume error of the block | 5.6% |
| Cells turned inside out | at most 1 of 1,080 at a time |
| Repeated run | identical |
| Cape, 713 particles, 12 steps | 2.0 ms |
| Rope, 37 particles, 32 steps | 0.09 ms |
| Block, 343 particles, 12 steps | 1.1 ms |
| Worst tick for all three | 10.7 ms |

Times are from one core of a shared Linux x86-64 virtual machine. A crowded fold causes the worst tick.

Tests also check that a hanging weight pulls with its own weight, swings with the period of a pendulum, and that a hook neither gains nor loses momentum.

## Limits

- Different soft objects do not touch each other, and they do not push loose physics bodies except through hooks.
- Contact works between particles, so a thin spike can poke through between them.
- Objects do not tear, and they never fall asleep.
