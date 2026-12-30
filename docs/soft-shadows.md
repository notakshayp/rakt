# Soft shadows

[Rays to a light](../engine/panels_lit.blood) · [Places on a light](../engine/panels_spot.blood) · [Example](../examples/consumer/softcheck/main.blood) · [Check](../bench/soft_shadows.blood)

`rakt.panels.lit` gives the light from a [rectangle, disc or ball](panels.md), less what stands in its way. A shadow is sharp where the blocker touches the floor and grows softer behind it. This CPU module is for stills and baking. The renderers do not use it.

Each row shows one light with the hard shadow of one ray, with 16 rays, with 256 rays, and from a sum that shares no code with the engine.

![A rectangle beside a plinth, a bar and a ball](evidence/soft-shadows-rectangle.png)
![A disc above the same room](evidence/soft-shadows-disc.png)
![A ball above the same room](evidence/soft-shadows-ball.png)

The floor below the edge of a sheet, seen from above, for lights 0.5, 1 and 2 m wide. The orange marks are where a closed form puts 10% and 90% of the light.

![Three soft edges that grow with the light](evidence/soft-shadows-sizes.png)

## Use

1. Make a light as in [Lights with a size](panels.md).
2. Call `rakt.rays.build` with the triangles that stand still. Build a small tree for each thing that moves, again when it moves. Keep all of them in one `Vec<rakt.rays.Rays>`.
3. Call `lit` with the light, the trees, the place and its normal, a number of rays and a turn. Multiply the result by the power and the color, as with `incoming`.

```blood
let e = rakt.panels.lit(light,trees,place,normal,16,pixel) ?? return .None
```

`None` means the same as for `incoming`, a number of rays outside 1 to 1,024, or a [tube](tube-lights.md), whose soft shadows are still open. A tube gives `None` everywhere, also where `incoming` is 0.

**Rays.** Take 16 for speed and 256 for a still picture. One ray gives a hard shadow: it goes to the middle of the light, or to one place in its part above the horizon.

**Turn.** The same turn gives the same answer. One turn for a whole picture shows bands in the soft edge. Another turn for each pixel shows grain instead. The mean of many turns comes closer to the truth if each has 16 rays or more and the light is not very near.

**Many lights.** Ask for one ray where `rakt.panels.far` says that a light may count as a point. The soft edge is lost there. A light that gives nothing costs no ray.

## How it works

1. `incoming` gives the light as if nothing were in the way.
2. Points are spread evenly over the light, in the pattern of Hammersley (Wong, Luk and Heng, *Sampling with Hammersley and Halton points*, 1997). The turn shifts all of them. For a disc, and for a ball as the place sees it, `spot` turns the square into a circle without a seam (Shirley and Chiu, *A low distortion map between disk and square*, 1997).
3. Where the horizon cuts the light, only the part above it gets points: a box around it on a rectangle, and lines from the horizon to the rim on a disc or a ball, with more points where they are high.
4. Each point counts by the light it sends: both angles, the squared distance and its part of the surface.
5. One ray goes to each point. The result is the light of step 1 times the open part of all counts (Heitz, Hill and McGuire, *Combining analytic direct illumination and stochastic shadows*, 2018).

So a place that sees all of the light gets `incoming` to the last bit, and one that sees nothing gets exactly 0. Only the soft edge has an error. Counting each open ray alike is wrong with any number of rays: by 11% on average where the horizon cuts a rectangle.

## Check it

The **Soft shadows of lights with a size** row in the [shared suite](benchmarks.md) runs the example. In an exported SDK:

```sh
blood run softcheck.main --release
```

It writes the pictures above and three tiny control files to `soft-results`, and prints a report in JSON.

The error is the difference from the sum, in percent of the unshadowed light at the same place. Only places that see a part of the light count. The sum has its own shapes and takes up to 2 million points of its own for a place.

| 256 rays, mean / worst error | Target | Rectangle | Disc | Ball |
| --- | ---: | ---: | ---: | ---: |
| Straight edge | 0.5 / 3% | 0.22 / 1.1% | 0.35 / 1.8% | 0.41 / 2.2% |
| Bars of 1, 3 and 6 cm | 0.5 / 3% | 0.21 / 1.1% | 0.42 / 2.2% | 0.41 / 2.3% |
| Window, its middle 0.3 m above the floor | 0.5 / 3% | 0.20 / 1.1% | | |
| Window, its middle level with the floor | 0.5 / 3% | | 0.32 / 1.6% | 0.35 / 1.8% |
| Window, its middle 0.3 m below the floor | 0.5 / 3% | | 0.46 / 2.2% | 0.40 / 2.7% |
| Next to a box | 0.5 / 3% | 0.18 / 0.9% | | |
| Under a stone ball | 0.5 / 3% | 0.32 / 1.2% | | |
| Fence of 2 cm bars | 1.5 / 5% | 0.81 / 3.1% | | |

| | Target | Result |
| --- | ---: | ---: |
| 16 rays, highest mean / worst error without the fence | 5 / 20% | 3.9 / 19.3% |
| 10% to 90% width of six soft edges, against closed forms | 5% | 0.3% |
| Share of the light at 20 places, against closed forms, in points of 100 | 1.5 | 1.0 |
| Mean of 1,024 turns of 16 rays, 0.5 m from a light of 2 × 1 m, in points of 100 | 0.5 | 0.1 |
| Places in full light or full shadow that differ from `incoming` or 0, of 12,200 | 0 | 0 |

Each check has a mistake planted beside it that must fail: 4 rays, one ray, equal counts, rays that start on the surface, a sheet that did not move.

The tables are for one turn at each place. Every mean also held over 32 other turns and in the pictures. The worst place missed its target here:

| | Target | Places past it | Worst |
| --- | ---: | ---: | ---: |
| Edge under the disc, 256 rays | 3% | 2 of 6,528 | 3.05% |
| Bars under the disc and the ball, 16 rays | 20% | 3 of 17,408 | 21.6% |
| Fence under the disc and the ball, 256 rays | 5% | 6 of 15,360 | 5.7% |
| Random boxes in front of balls, 256 rays | 3% | 1 of 291 | 3.1% |
| Pictures above, 256 rays | 3% | 3 of 6,934 | 3.6% |
| Pictures above, 16 rays | 20% | 3 of 6,934 | 26% |

| Time to light one place | 1 light | 32 lights | 256 lights |
| --- | ---: | ---: | ---: |
| Point lamp, 1 ray | 0.28 µs | 11 µs | 76 µs |
| Rectangle, 16 rays | 1.2 µs | 81 µs | 581 µs |
| Disc, 16 rays | 1.5 µs | 97 µs | 705 µs |
| Ball, 16 rays | 4.3 µs | 145 µs | 1,131 µs |

One core of a shared Linux x86-64 virtual machine, 17,000 triangles in two trees. With one ray for the 80% that are far, 256 lights take 196 to 273 µs. Nothing is allocated.

## Limits

- Thin things are the hard case. 16 rays see a fence of 2 cm bars with an error of 7 to 8% on average and up to 44%.
- Nearer to a flat light than about a fifth of its width, the targets are missed, and more turns do not help. 0.1 m from a light 1 m wide the error is 7.6% on average and 54% at worst with 16 rays, 0.52% and 6.0% with 256.
- A place exactly on the line where two walls meet can turn black. Move it a little into the room.
- Rays start 0.5 mm off the surface and stop 0.5 mm short of the light (`LIFT`). Something closer than that casts no shadow. The shadow of a thing a few centimetres away moves by a few percent of its soft edge.
- Leave the glowing surface itself, and a glass globe around a lamp, out of the trees. They would hide the light.
- Everything in a tree blocks all light. There is no glass, and no leaf with holes.
- There are no shadows in shiny reflection.
- Nothing was measured on a Mac.
