# Shiny light from lights with a size

[Light on a finish](../engine/finish_panels.blood) · [Outline of a light](../engine/panels_outline.blood) · [Example](../examples/consumer/shinecheck/main.blood) · [Check](../bench/shine.blood)

A smooth floor mirrors the shape of a lamp. `rakt.finish.panel` works out that reflection for a rectangle, a disc or a ball of [`rakt.panels`](panels.md), together with the matte light. It needs no lookup table. This is a CPU module. **`panel` casts no shadow yet**, so its light shines through things. [`rakt.panels.lit`](soft-shadows.md) has soft shadows for matte light only.

The rows show each light with `panel`, by the reference and as a point lamp. The columns are the roughness of the floor. The eye sees most of the floor at a flat angle.

![Rectangle, disc and ball over a gold floor](evidence/shiny-lights-metal.png)
![The same lights over a varnished floor](evidence/shiny-lights-varnish.png)

## Use

1. Make a light with `rakt.panels.rectangle`, `disc` or `ball`.
2. Describe the surface with a `rakt.finish.Material`. Its `sample` holds `albedo`, `normal`, `roughness`, `metalness`, `occlusion` and `alpha`. `ior` sets how much a surface that is not metal reflects; the default of 1.5 is 4% seen straight on.
3. Call `rakt.finish.prepare` with the material and the direction to the eye. One `Hit` serves every light at that place.
4. Call `rakt.finish.panel` with the `Hit`, the light, the place and the power of the lamp. The result goes towards the eye. It already holds the color of the surface and the angle to the light, so add up the results of all lights and multiply by nothing more.

```blood
let l = rakt.panels.disc(rakt.spatial.v(0.0,2.0,3.0),rakt.spatial.v(0.0,-1.0,-1.0),0.4,20.0) ?? return .None
let h = rakt.finish.prepare(material,to_eye) ?? return .None
let color = rakt.finish.panel(h,l,place,rakt.spatial.v(60.0,55.0,45.0)) ?? return .None
```

`None` means that something was wrong. That is everything `rakt.panels.incoming` refuses, a [tube](tube-lights.md) wherever the place is, a power below 0 or above 65,504 or one that is not finite, and a material with a coat, sheen, flakes, brushed metal or transmission. `prepare` refuses a roughness below 0.05.

Power means the same as for [`incoming`](panels.md#brightness): far away and straight in front, the light gives what a lamp of that power gives with `rakt.finish.light`.

## How it works

A surface counts as many tiny mirrors, as everywhere in `rakt.finish`. The light reaches the eye by those that face halfway between the two.

- **A ball of mirrors.** Squash all heights by the roughness squared, and the mirrors that the eye can see fill an even half ball, even as the eye sees it (Dupuy and Benyoub, *Sampling visible GGX normals with spherical caps*, 2023). The light covers a patch of that ball. The part of the picture that the patch takes up is the share of the mirrors that show the light.
- **The rim of the patch.** `rakt.panels.outline` gives the outline of the light, cut at the horizon of the surface. Its sides are exact also for a disc and a ball. Each side is halved until every piece is almost straight. That puts pieces where the reflection is narrow.
- **What each spot passes on.** The mirrors hide some of the light from each other, and reflect more at a flat angle. Both change across the patch. So it is summed from its middle outwards, in 4 steps for a small light 15 for one that fills the sky, and a few more for a large one that the horizon cuts.
- **Matte light** uses the same sum on the ways to the light themselves.

A far light counts as a point. Half its size over its distance must then be at most 1/96, and at most 0.2 times the roughness squared times the cosine of the angle to the eye. The light must also be clear of the horizon. This is stricter than the rule for matte light, because a smooth surface shows the shape of a lamp from much further away.

## Check it

The **Shiny light from lights with a size** row in the [shared suite](benchmarks.md) runs the example. In an exported SDK:

```sh
blood run shinecheck.main --release
```

It prints its figures and writes `shine-results/metal.png` and `shine-results/varnish.png`. The two pictures above are those files, unchanged.

The reference never asks for the outline or for `panel`. It sends random paths from the surface and tests them against the real shape, and it picks points on the real shape. Both must agree within three standard errors. The errors here are for the worst of red, green and blue.

| Against the reference, worst of the three shapes | Target | Roughness 0.1 | 0.25 | 0.5 | 0.75 | 1.0 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Metal, mean difference | 2%, from 0.5 on 5% | 0.17% | 0.27% | 0.22% | 0.15% | 0.13% |
| Metal, worst pixel, of the brightest | 12% | 0.53% | 0.80% | 0.74% | 1.13% | 0.33% |
| Metal, noise in the reference | 0.4% | 0.21% | 0.33% | 0.27% | 0.17% | 0.11% |
| Metal, mean difference of a point lamp, best of the three | | 123% | 93% | 26% | 5.76% | 1.10% |
| Varnish, mean difference | 3%, from 0.5 on 8% | 0.26% | 0.47% | 0.41% | 0.28% | 0.24% |
| Varnish, worst pixel, of the brightest | 20% | 0.71% | 1.41% | 1.65% | 0.96% | 0.87% |
| Varnish, noise in the reference | 0.6% | 0.32% | 0.56% | 0.47% | 0.26% | 0.20% |
| Varnish, mean difference of a point lamp, best of the three | | 124% | 97% | 26% | 7.53% | 5.87% |

What is left is mostly noise in the reference.

| Other claims | Target | Result | A planted mistake |
| --- | ---: | ---: | ---: |
| Share of the mirrors that a rectangle covers, 5 places, against sums made outside the repository | 0.02% | Below it | Roughness not squared: over 5% |
| Ball of 0.2 m, 2 m above, seen straight down, 5 roughness values against a formula | 0.5% | 0.2% | Roughness not squared: 44% or more |
| Light that fills the sky, against a white sky, 100 views | 1% | 0.7% | Share taken as whole: up to 226% |
| Smooth metal, eye within 3 degrees of the floor, of a white sky: mean and worst of 600 | 0.3%, 2% | 0.06%, 0.31% | 16 even steps along each side: up to 1,174% |
| Far light as a point, of the most that it can give, 23,976 places | 2% | 1.4% | The rule for matte light: up to 59,466% |
| Small light with its shape, 5 half sizes away and more, the same | 3% | 2.4%, with 1.1% noise | |
| Random paths against points on the light, in standard errors | 3 | 2.8 | A mistake put into one: 91 or more |

| Time to light one place | 1 light | 32 lights | 256 lights |
| --- | ---: | ---: | ---: |
| Point lamp with `rakt.finish.light` | 140 ns | 3.2 µs | 27 µs |
| Rectangle | 2.5 µs | 56 µs | 461 µs |
| Disc | 3.3 µs | 70 µs | 557 µs |
| Ball | 3.2 µs | 108 µs | 877 µs |

Times are from one core of a shared Linux x86-64 virtual machine with other work running, over all five roughness values. Take them as a rough guide. Here a light with a size took 17 to 34 times as long as a point lamp. In other runs of the same code it was up to 71 times. Times on a Mac are still open.

## Limits

- No shadows, light profiles or textured lights. `panel` refuses a tube.
- No coat, sheen, flakes, brushed metal or transmission. `panel` refuses them.
- `rakt.surface.shade`, the Metal renderer and the Vulkan renderer do not use this.
- A light that fills the sky can come out up to about 0.7% above or 0.8% below a white sky with an `ior` of 1.5, and about 1.1% with one of 1.34. This is an error of the method and not noise.
- Closer than about 0.1 µm to a flat light the result can be far off.
- Far from the mirrored direction on a smooth surface, the tiny light that is left can be off by all of itself. That is about 0.0003% of a white sky.
- Where a light becomes a point, the reflection can step by about 1.4% of the most that the light can give. Where the number of steps changes, it can step by about 0.6% of its value.
- Light that bounces between the tiny mirrors is missing, as in all of `rakt.finish`. Rough metal is therefore too dark.
