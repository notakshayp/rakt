# Soft shadows

[Rays to a light](../engine/panels_lit.blood) · [Places on a light](../engine/panels_spot.blood) · [Example](../examples/consumer/softcheck/main.blood) · [Check](../bench/soft_shadows.blood)

`rakt.panels.lit` gives the light from a [rectangle, disc or ball](panels.md), less what stands in its way. A shadow is sharp where the blocker touches the floor and grows softer behind it. This is a CPU module for stills and baking, not for a live frame.

Each row shows one light with the hard shadow of one ray, with 16 rays, with 256 rays, and from a sum that shares no code with the engine.

![A rectangle beside a plinth, a bar and a ball](evidence/soft-shadows-rectangle.png)
![A disc above the same room](evidence/soft-shadows-disc.png)
![A ball above the same room](evidence/soft-shadows-ball.png)

The floor below the straight edge of a sheet, seen from above, for lights 0.5, 1 and 2 m wide. The orange marks are where a closed form puts 10% and 90% of the light.

![Three soft edges that grow with the light](evidence/soft-shadows-sizes.png)

## Use

1. Make a light as in [Lights with a size](panels.md).
2. Call `rakt.rays.build` with the triangles that stand still. Build a small tree for each thing that moves, again when it moves. Keep all of them in one `Vec<rakt.rays.Rays>`.
3. Call `lit` with the light, the trees, the place and its normal, a number of rays and a turn. Multiply the result by the power and the color, as with `incoming`.

```blood
let e = rakt.panels.lit(light,trees,place,normal,16,pixel) ?? return .None
```

`None` means what it means for `incoming`, or that the number of rays is not 1 to 1,024.

**Rays.** Take 16 for speed and 256 for a still picture. One ray goes to the middle of the light, or of its part above the horizon, and gives a hard shadow.

**Turn.** The same turn gives the same answer. One turn for a whole picture shows bands in the soft edge. Another turn for each pixel shows grain instead. The mean of calls with different turns comes closer to the truth if each call has 16 rays or more and the light is not very near.

**Many lights.** `lit` does not spare rays by itself. The caller may ask for one ray where `rakt.panels.far` says that a light may count as a point. The soft edge is lost there. A light that gives nothing costs no ray.

## How it works

1. `incoming` gives the light as if nothing were in the way.
2. `spot` spreads points evenly over the light, in the pattern of Hammersley (Wong, Luk and Heng, *Sampling with Hammersley and Halton points*, 1997). The turn shifts all of them. For a disc a square is laid over it without a seam (Shirley and Chiu, *A low distortion map between disk and square*, 1997). For a ball the points are even over the round outline that the place sees. Where the horizon cuts the light, only the part above it gets points: a box around it on a rectangle, lines from the horizon to the rim on a disc or a ball.
3. Each point counts by the light it sends: both angles, the squared distance and its part of the surface.
4. One ray goes to each point. The result is the light of step 1 times the open part of all counts (Heitz, Hill and McGuire, *Combining analytic direct illumination and stochastic shadows*, 2018).

So a place that sees all of the light gets `incoming` to the last bit, and one that sees nothing gets exactly 0. Only the soft edge has an error. Counting each open ray alike looks as smooth but is wrong with any number of rays: by 11% on average where the horizon cuts the light.

When all points of a rectangle miss the sliver above the horizon, one ray decides for it.

## Check it

The **Soft shadows of lights with a size** row in the [shared suite](benchmarks.md) runs the example. In an exported SDK:

```sh
blood run softcheck.main --release
```

It writes the pictures above to `soft-results` and a report in JSON.

The error is the difference from the sum, in percent of the unshadowed light at the same place. Only places that see a part of the light count. The sum has its own boxes, bars and balls and its own points, and takes up to 2 million of them for a place.

| Error with 256 rays | Target | Rectangle | Disc | Ball |
| --- | ---: | ---: | ---: | ---: |
| Straight edge, mean | 0.5% | 0.22% | 0.35% | 0.41% |
| Straight edge, worst | 3% | 1.1% | 1.8% | 2.2% |
| Bars of 1, 3 and 6 cm, mean | 0.5% | 0.21% | 0.42% | 0.41% |
| Bars, worst | 3% | 1.1% | 2.2% | 2.3% |
| Window that the horizon cuts, mean and worst | 0.5%, 3% | 0.20%, 1.1% | | |
| Next to a box, mean and worst | 0.5%, 3% | 0.18%, 0.9% | | |
| Under a ball, mean and worst | 0.5%, 3% | 0.32%, 1.2% | | |
| Fence of 2 cm bars, mean and worst | 1.5%, 5% | 0.81%, 3.1% | | |

| | Target | Result |
| --- | ---: | ---: |
| 16 rays without the fence, mean and worst | 5%, 20% | 2.4 to 3.5%, 13.3% |
| 10% to 90% width of six soft edges, against closed forms | 5% | 0.3% |
| Middle of the edge, of its whole width | 2% | 0.7% |
| Share of the light at 20 places, against closed forms, in points of 100 | 1.5 | 1.0 |
| Mean of 1,024 turns of 16 rays, 0.5 m from a light of 2 × 1 m, in points of 100 | 0.5 | 0.1 |
| Places in full light or full shadow that differ from `incoming` or 0, of 12,384 | 0 | 0 |

Each check has a mistake planted beside it that must fail: 4 rays, one ray, equal counts, rays that start on the surface, a sheet that did not move.

The worst place depends on the turn. The table is for one turn at each place. Over 32 other turns every mean stayed within its target, and so did every worst place of the rectangle. With 256 rays 2 of 6,464 places under the disc reached 3.01%. With 16 rays 3 of 17,376 behind the bars passed 20%, up to 21.7%. In the pictures 3 of 6,934 partly lit dots are off by more than 3% with 256 rays, up to 3.6%, and 3 by more than 20% with 16 rays, up to 26%.

| Time to light one place | 1 light | 32 lights | 256 lights |
| --- | ---: | ---: | ---: |
| Point lamp, 1 ray | 0.25 µs | 11 µs | 69 µs |
| Rectangle, 16 rays | 1.2 µs | 81 µs | 585 µs |
| Disc, 16 rays | 1.4 µs | 96 µs | 706 µs |
| Ball, 16 rays | 4.2 µs | 145 µs | 1,111 µs |
| Rectangle, 16 rays near and 1 far | 0.53 µs | 38 µs | 276 µs |
| Disc, 16 rays near and 1 far | 0.37 µs | 26 µs | 185 µs |
| Ball, 16 rays near and 1 far | 0.63 µs | 27 µs | 187 µs |

The lights hang over 60 boxes and a ball, 17,000 triangles in two trees. About 80% of them were far. Nothing is allocated. Times are from one core of a shared Linux x86-64 virtual machine and depend on the build and the machine.

## Limits

- Thin things are the hard case. 16 rays see a fence of 2 cm bars with an error of FENCE. Take 256.
- Nearer to a flat light than about a fifth of its width, the targets are missed. NEAR More turns do not help there.
- A place exactly on the line where two walls meet can turn black. Move it a little into the room.
- Rays start 0.5 mm off the surface and stop 0.5 mm short of the light (`LIFT`). Something closer than that casts no shadow. The start moves the shadow of a thing a few centimetres away by a few percent of its soft edge.
- Leave the glowing surface itself, and a glass globe around a lamp, out of the trees. They would hide the light.
- Everything in a tree blocks all light. There is no glass, and no leaf with holes.
- A tree cannot be moved or turned. Build it again.
- `lit` is for diffuse light. There are no shadows in shiny reflection.
- It does not choose among many lights. The Metal and Vulkan renderers do not use it.
- The same call gives the same bits in one build. Nothing was measured on a Mac.
