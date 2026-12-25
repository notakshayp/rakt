# Open ocean

[Waves](../engine/ocean.blood) · [Wakes](../engine/ocean_wake.blood) · [Example trip](../examples/consumer/prism/sailing.blood) · [Check](../bench/sailing.blood)

`rakt.ocean` makes a sea that runs in every direction. The wind raises the waves, boats leave wakes, and waves fade toward the shore. The game asks for heights from the same waves you see. Use [rakt.water](watersheds.md) for rivers and channels.

![A boat in swell, turning across its own wake and near a beach](evidence/ocean.png)

These pictures come from a CPU reference that looks up the sea for every pixel. The boat is a plain box.

## Use it

```blood
let sea = rakt.ocean.create(.{east:8.0,north:2.5},move shore) ?? return .None
let _ = rakt.ocean.advance(mut sea,seconds) ?? return .None
let here = rakt.ocean.surface(sea,x,z,seconds) ?? return .None
```

1. `Sea` sets the wind and how far it blows over open water. Take the wind from [rakt.atmosphere](atmosphere.md) to match the weather. Three tiles of 160, 37 and 8.3 m overlap, so the pattern does not visibly repeat.
2. `Shore` is a grid of ground heights. Waves shrink where the water gets shallow and foam where they stand too tall for the depth. Without a shore, the water is deep everywhere.
3. Call `advance` with the current time each tick. It makes new waves 30 times a second and blends between them, so the result does not depend on the frame rate.
4. `surface` gives height, depth, water motion and foam at a point. On dry land it gives the ground height. Pass height and motion to [vehicles](vehicles.md) as `Water`.

For wakes, create a `wake` square and `follow` the boat. Call `press` for each part of the hull, then `ripple` 30 times a second. Add `trace` to the ocean's height.

## Check it

The **Open ocean** row in the [shared suite](benchmarks.md) sails for 95 seconds through swell, turns across the boat's own wake and runs up a beach. In an exported SDK:

```sh
blood run sailcheck.main --release
```

| Measured | Result |
| --- | ---: |
| Significant wave height | 1.25 m, 1.38 m expected from the wind |
| Largest step across a tile edge, over 1 mm | 0.0003 m |
| Final state at 30 and 144 Hz | identical |
| Tallest ripple in the wake | 0.64 m |
| Own wake met ahead of the bow | 0.09 m |
| Boat aground | after 73 s |
| New waves, 30 times a second | 1.4 ms |
| Ripples on 160 by 160 cells, 30 times a second | 1.1 ms |
| One height query | 0.5 µs |
| Memory | 2.6 MB |

Times are from one core of a shared Linux x86-64 virtual machine.

The sea follows the JONSWAP spectrum. Tests compare it with a direct sum over frequency, and compare the fast transform with a slow one. A simpler rule for the same wind and distance gives about 1.05 m, so treat wave heights as plausible rather than a forecast. The random seed also makes each sea a little higher or lower.

## Limits

The Metal version, GPU heights, GPU time and GPU memory are not done. Waves do not bend toward the shore, curl over or run up the sand. Wakes exist only inside their square and pass through other boats and islands.
