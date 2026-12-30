# Tube lights

[Light](../engine/panels_tube.blood) · [Example](../examples/consumer/tubecheck/main.blood) · [Check](../bench/tube.blood) · [Other lights with a size](panels.md)

`rakt.panels.tube` is a fluorescent tube: round, equally bright all over its side, with dark flat ends. The light on a surface is exact, also close up and where the horizon of the surface cuts the tube. This is a CPU module.

Each row shows the same tube as a point, as a tube, and by many samples. It runs into the wall on the right. The second row looks along it, so its dark end shows.

![A tube that runs into a wall, from the side](evidence/tube-lights-side.png)
![The same tube from its end](evidence/tube-lights-end.png)

## Use

```blood
let l = rakt.panels.tube(place,along,1.2,0.013,30.0) ?? return .None
let light = (rakt.panels.incoming(l,p,normal) ?? return .None)*power
```

`place` is the middle and `along` the direction of the length. Then come the length, the radius and the reach, in metres. `incoming`, `swift`, `far`, `as_point`, `sampled`, `area` and `half` work as for the [other lights](panels.md), and one list can hold all kinds.

`None` means that something was wrong: a length or radius outside 0.001 to 1,000 m, a tube shorter than it is wide, an axis without length, a reach that ends inside the tube, or a place inside it. Use a ball or a disc for a drum.

## Brightness

Power means the same as for a [`Lamp`](lamps.md): far away and straight across from the middle, a tube gives what a point lamp of that power gives. It dims towards its ends, and beyond an end, inside its width, there is no light at all. In all directions together a tube gives π² times its power. A point lamp gives 4π times.

## How it works

Seen from any place, the bright part of a tube is bounded by two straight lines, where the view just touches the side, and by the near arc of each end. The light from an even surface depends only on that outline (Lambert, *Photometria*, 1760). The integral along a line and along an arc of a circle both have a closed form, the second one from the [disc](panels.md#how-it-works). Parts below the horizon are left out.

Replacing each arc by 8 straight pieces was tried first, outside the repository. It was up to 2% off the light at places close by and just beyond an end. A flat strip in place of the tube is 1% off for a radius of 2 cm at 1 m, and more for thicker tubes.

## Far tubes

A place sees the near side of a tube, which is closer than its middle. A tube therefore counts as a point only from the larger of 12 half sizes and 160 radii. For 1.2 m by 26 mm that is 7.2 m, set by the length. For a tube 1 m long and 20 cm thick it is 16 m. The horizon rule of the [other lights](panels.md#far-lights) holds as well.

## Check it

The **Tube lights** row in the [shared suite](benchmarks.md) runs the example. In an exported SDK:

```sh
blood run tubecheck.main --release
```

The last column is a wrong answer from the same run, which has to miss. The places beside the surface and the wrong inputs have none.

| Claim | Target | Result | Wrong answer |
| --- | ---: | ---: | --- |
| 27 places, against SciPy 1.18.1 over the round side | 0.05% | 1e-10% | A flat strip: 1.0% |
| Tube of 1,000 m, against π·radius/distance | 1e-6, never above π | 3e-9 | Radius taken for the diameter: half |
| Tube of 1 mm radius, against three thin closed forms | 0.1% | 0.012% | A row of dots: 4.8%. No cut at the horizon: 100% |
| 8 places past an end or behind the horizon | exactly 0 | 0 | A row of dots: 0.45 |
| All the light through a ball of 5 m, against π² | 0.1% | 0.00001% | A point lamp: 27% |
| Turned to 2,000 directions, ends swapped | 1e-9 | 3e-15 | Only the tube turned: 38% |
| 24,000 places on or right beside the surface | 0 to π | all | |
| Far tube as a point, of the most light at that distance, 117,342 places | 1% | 0.91% | Only 12 half sizes: 7.9%. 3 half sizes: 27% |
| Wrong inputs | refused | 32 of 32 | |

| Against samples, of the mean light | Target | Side | End |
| --- | ---: | ---: | ---: |
| Mean difference | 0.5% | 0.05% | 0.04% |
| Worst pixel | 3% | 0.9% | 0.6% |
| Mean difference as a point | | 21% | 31% |

The finished pictures are read back from their files. The first two parts must have exactly the colors that the point and the tube give. The third differs from the second by at most 0.04 of 255 steps on average, and the first by 4 or more.

What is left against samples is noise in the samples. The example doubles them, up to 524,288 for a pixel. On the wall close beside the tube that is still too coarse. For those 221 of the 68,074 pixels compared it adds up the round side itself, with most steps close to the place. The other 22 show the tube where it enters the wall. The place behind it lies inside the tube, so there is no light to compare.

| Time to light one place | 1 light | 32 lights | 256 lights |
| --- | ---: | ---: | ---: |
| Point lamp | 15 ns | 0.25 µs | 1.9 µs |
| Rectangle | 98 ns | 2.5 µs | 20 µs |
| Tube | 211 ns | 6.9 µs | 55 µs |
| Tube, `swift` | 108 ns | 3.8 µs | 30 µs |

About 70% of the tubes were far enough to count as points. Times are from one core of a busy, shared Linux x86-64 virtual machine, so compare the rows and not the values. With many lights a tube took 2 to 3 times as long as a rectangle.

## Limits

- `incoming` and `swift` shine through things. `lit` and `spot` give `None` for every tube, also where its light is 0. Shadows of a tube are open, see [#251](https://github.com/notakshayp/rakt/issues/251).
- The ends are flat and dark, and the side is equally bright all over. Round or glowing ends are not covered.
- No shiny reflection or light profiles. For lumen, see [Light units](light-units.md).
- A point is a poor stand-in close to the axis, where there is little light. At 5 degrees from it `swift` starts up to 12% too bright, and closer to it more. For 1.2 m by 26 mm it is 2%. Straight beyond an end it still gives a little light where only the dark end shows. Use `incoming` there.
- Light fades towards the reach from the middle, so a long tube with a short reach is dim near its ends.
- The Metal and Vulkan renderers do not use this. Nothing was measured on a Mac.
