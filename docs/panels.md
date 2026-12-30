# Lights with a size

[Lights](../engine/panels.blood) · [Example](../examples/consumer/panelcheck/main.blood) · [Check](../bench/panels.blood)

`rakt.panels` works out the diffuse light that reaches a surface from a rectangle, a disc or a ball. Each is equally bright all over. This is a CPU module. Here the lights shine through things. `lit` gives them [soft shadows](soft-shadows.md).

Each row shows the same light as a point, with its real shape, and by many samples.

![A rectangle beside a plinth](evidence/panels-rectangle.png)
![A tilted disc above the room](evidence/panels-disc.png)
![A ball in the middle of the room](evidence/panels-ball.png)

## Use

1. Make a light with `rectangle`, `disc` or `ball`. Sizes are in metres. Flat lights shine to one side, where `way` points.
2. Call `incoming` with a place and the normal of the surface. Multiply the result by the power of the lamp and the color of the surface.
3. Call `swift` instead to treat far flat lights as points.

`None` means that something was wrong. That is a size outside 0.001 to 1,000 m, a direction without length, a number that is not finite, a place more than 1,000 km from zero on an axis, a reach that does not leave the light or is 10 km or more, or a place inside a ball.

## Brightness

Power means the same as for a [`Lamp`](lamps.md): far away and straight in front, a light with a size gives what a point lamp of that power gives. Its brightness is the power over `area`, so a larger light of the same power is less bright. Light fades towards `reach` in the same way, measured from the middle.

There are three differences from `rakt.lamps.incoming`:

- The result already holds the angle at the surface.
- A flat light also dims with the angle to its face.
- A lamp divides by the squared distance plus 0.01 m², which keeps it finite at no distance. A real size does that by itself. A lamp is therefore 1% dimmer at 1 m and 0.01% at 10 m.

## How it works

- **Rectangle.** The light from an even flat shape is a sum over its edges (Lambert, *Photometria*, 1760). The part below the horizon of the surface is cut off first.
- **Disc.** The same integral along the outline (Sparrow, *A new and simpler formulation for radiative angle factors*, 1963), solved here for an arc of the rim and the straight cut at the horizon.
- **Ball.** The formula with the horizon from Snyder, *Area light sources for real-time graphics*, 1996, as given by Lagarde and de Rousiers, *Moving Frostbite to physically based rendering*, 2014.

Everything behind a flat light, and its own plane, stays dark. A place that rounding alone moves off the plane counts as on it. Near the face the light goes to pi times the brightness and no further, before the fading.

`sampled` is the reference. It spreads samples over the light. It shares only the checks and the fading with `incoming`. The same seed gives the same answer. It is too coarse for a place nearer to the light than a few gaps between samples.

## Far lights

`far` says when a light may count as a point. Both must hold:

1. The place is at least 12 half sizes from the middle. The half size of a rectangle is half its diagonal.
2. The whole ball around the light is above the horizon of the surface, or below it.

The error falls with the square of the distance. Without the second rule a light cut by the horizon would be further off. A ball above the horizon gives exactly what a point gives, so `swift` always uses its full formula.

## Check it

The **Lights with a size** row in the [shared suite](benchmarks.md) runs the example. In an exported SDK:

```sh
blood run panelcheck.main --release
```

| Error | Target | Result |
| --- | ---: | ---: |
| Against SciPy 1.18.1, 9 places in the room and 23 in the unit tests | 0.0001% | Below it |
| Far light as a point, of the most light at that distance, 303,412 places | 1% | 0.65% |

| Against samples, of the mean light | Target | Rectangle | Disc | Ball |
| --- | ---: | ---: | ---: | ---: |
| Mean difference | 0.5% | 0.04% | 0.06% | 0.04% |
| Worst pixel | 3% | 2.2% | 1.2% | 0.5% |
| Mean difference as a point | | 17% | 5.7% | 0.6% |

What is left against samples is noise in the samples. The reference doubles them, up to 524,288 for a pixel, until their own spread is small.

| Time to light one place | 1 light | 32 lights | 256 lights |
| --- | ---: | ---: | ---: |
| Point lamp | 12 ns | 0.21 µs | 1.6 µs |
| Rectangle | 79 ns | 2.1 µs | 17 µs |
| Disc | 64 ns | 1.5 µs | 13 µs |
| Ball | 28 ns | 0.54 µs | 4.4 µs |
| Rectangle, `swift` | 44 ns | 1.4 µs | 11 µs |
| Disc, `swift` | 35 ns | 0.93 µs | 7.5 µs |

About 80% of the lights were far enough to count as points. Times are from one core of a shared Linux x86-64 virtual machine. They depend on the build and the machine, even for the same source. With many lights a rectangle took 10 to 12 times as long as a point lamp, a disc 5 to 9 times and a ball 2 to 6 times.

## Limits

- `incoming`, `swift` and `sampled` shine through things; `lit` does not. Open parts are listed in [#251](https://github.com/notakshayp/rakt/issues/251). [Tubes](tube-lights.md) have their own guide.
- The Metal and Vulkan renderers do not use this. Nothing was measured on a graphics device or a Mac.
- `rakt.lamps.sort` does not know these lights yet.
- Switching between the shape and a point can step by up to the error above. Where the light meets the surface or its own face at a flat angle, that was up to about 6% of the little light that is there.
- The fading is measured from the middle. A long light with a short reach is therefore dim near its ends, even close to its face.
- `incoming` loses digits for tiny lights very far away. A square of 1 mm was off by about 0.01% at 1 km and 0.5% at 9 km. `swift` uses a point there.
