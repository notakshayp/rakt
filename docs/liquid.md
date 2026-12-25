# Pouring liquid

[Solver](../engine/liquid.blood) · [Example](../examples/consumer/prism/pour.blood) · [Check](../bench/pour.blood)

`rakt.liquid` moves water you can spill, pour and splash. It is made of drops that each carry the same volume, so water never appears or disappears. Use the [ocean](ocean.md) for open water and [runoff](runoff.md) for rain and lakes.

![A dam breaking around a crate, a jug pouring, and a waterfall](evidence/liquid.png)

These are CPU views. The surface, its thickness and its foam come from the drops themselves.

## Use it

1. `create` a `Pool`. `size` is the side of the cube of water in one drop, `most` caps the drops, and `thick` runs from water at 0 to syrup at 1.
2. `fill` a box with still water, or pass `Tap`s to `flow`.
3. Describe solids as `Box`es. Give walls and jugs their place, speed and spin each tick. Tie a box to a physics body with `body`, and the water pushes that body back.
4. Call `flow` once per 120 Hz tick, before the physics step. `Drain` boxes take water out.
5. Read `ledger`. Water poured always equals water held plus water drained.
6. For drawing, `surface` builds a smooth field, and `look` gives the amount of water and foam at a point. Treat 0.45 or more as inside.

To trade water with lakes, pick a size with whole millilitres, such as 0.04 m for 64 ml. `rakt.runoff.take` removes water from a basin, `release` turns it into drops, and `rakt.runoff.give` returns what `drained` counts.

## Check it

The **Pouring liquid** row in the [shared suite](benchmarks.md) runs three scenes for six seconds each. In an exported SDK:

```sh
blood run pourcheck.main --release
```

| Measured | Result |
| --- | ---: |
| Both lakes and the water between them | 250,000 ml before and after |
| Height of a 3.6 kg crate in the settled water | 0.232 m, 0.225 m expected |
| Water level after the dam broke | 0.207 m, 0.215 m expected |
| Water from the jug that landed in the basin | 99% at the end, with three drops still falling in |
| Drops inside solids or spilled through walls | 0 |
| Average squeeze of packed water, worst tick | 1.1% |
| Dam, 1,232 drops, p50 / p95 | 6.7 / 8.1 ms |
| Waterfall, up to 1,611 drops, p50 / p95 | 5.9 / 9.5 ms |
| Working memory, largest scene | 2.2 MB |
| Building the surface | 0.7 ms |
| First two seconds of the dam, run again | identical |

Times are from one core of a shared Linux x86-64 virtual machine.

## Limits

- The Metal version and its GPU time are not done. These scenes are too costly for a game frame at this size.
- A solid that starts flat on the floor stays there, because no drop fits under it to lift it.
- Solids are boxes. Walls should be at least two drops thick.
- Water has no surface tension, so thin streams break into drops early.
- Drops thrown far apart are drawn by the game as spray. The smooth surface leaves them out.
