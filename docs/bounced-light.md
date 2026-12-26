# Bounced light

[Probes](../engine/bounce.blood) · [Rays](../engine/rays.blood) · [Example](../examples/consumer/prism/glow.blood) · [Check](../bench/glow.blood)

`rakt.bounce` adds the light that surfaces pass on to each other: from the sun, the sky, lamps and anything that glows. It works in any scene made of triangles. This is the CPU reference that the Metal renderer will follow.

![The same room without and with bounced light, random paths, dusk, the closed door, and a tunnel](evidence/bounced-light.png)

From the top left: direct light only, with the probes, random paths for comparison, dusk, the door closed, and a car in a tunnel.

## Use it

1. Turn each group of triangles that moves together into a `part`, and list the surfaces in `stuff`.
2. Create a `grid` of probes. They place themselves: probes in walls step out or switch off, and those far from any surface sleep.
3. Call `update` every frame with a budget. Each update adds a bounce, so light keeps spreading.
4. Call `light` for a surface point, and multiply the result with its color. Add `direct` for the sun and lamps.

Call `changed` when something moves. Only probes nearby, or those that can see the place, are updated first. Use `changed_sky` for the time of day.

`follow` moves the grid with the player. Probes that stay in it keep their light. Surfaces up to one step outside use the nearest probes, and those further out get no bounced light.

`rakt.rays` finds what a ray meets among many triangles, and also works on its own.

## Check it

The **Bounced light** row in the [shared suite](benchmarks.md) runs the example. In an exported SDK:

```sh
blood run glowcheck.main --release
```

Differences are the mean over surface points, as a part of the mean light there. The comparison uses 1,000 random paths with up to eight bounces for each point.

| Measured | Result |
| --- | ---: |
| Difference in the room with the open door | 19% |
| The same with a single exact bounce | 53% |
| Noise of the random paths themselves | 6.5% |
| Light behind a closed wall of 10 cm, where there should be none | 1.0% |
| Probes stirred by the door | 41% |
| Frames until the light settles, from an error of 44% | 15 |
| Difference after dusk | 31% |
| Change in one frame when nothing moves | 0.01% |
| Difference in the tunnel, with the car moving | 28% |
| New probes when the grid moves by one step | 96 of 2,304 |
| Updating 256 probes, p95 | 40 ms, or 12 ms [on every core](frame-crew.md#share-the-picture-systems) |
| One surface point | 0.7 µs |
| Memory for 1,638 probes | 3.2 MB |

Times are from one core of a shared Linux x86-64 virtual machine.

## Limits

- The Metal renderer does not use this yet. GPU time and memory are not measured. The CPU version is too slow for play.
- Probes stand 0.8 m apart here. Detail smaller than that is lost, such as soft contact shadows.
- Differences grow when light is weak or moves fast, as at dusk and in the tunnel.
- Thin walls still let a little light through. Use walls of at least an eighth of the probe distance.
- Small bright things light nearby surfaces unevenly.
- Reflections in shiny surfaces are not included.
