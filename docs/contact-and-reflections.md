# Contact shadows and reflections

[Code](../engine/nearby.blood) · [Example](../examples/consumer/prism/gallery.blood) · [Check](../bench/gallery.blood)

`rakt.nearby` darkens corners and places where things touch, and lets surfaces of any roughness reflect their surroundings. It works from the picture itself, with a probe for what the picture does not show. This is the CPU reference that the Metal renderer will follow.

![A gallery without and with contact shadows and reflections, exact rays, and contact shadows alone](evidence/contact-and-reflections.png)

From the top left: without both, with both, exact rays at half the size, and contact shadows alone.

## Use it

Fill a `Shot` with the depth, direction and light of each pixel.

1. `openness` tells how much of the space above each pixel is open. Multiply soft light with it, but not the sun or lamps.
2. `probe` stores the light around one place. Give it the box of the room, so that reflected walls lie where the real ones are.
3. `reflect` sends one ray for each shiny pixel. It follows the ray over the screen and asks the probe when it finds nothing there.
4. `smooth` averages with neighbours on the same surface.
5. `settle` blends with earlier frames. It finds old values again after the view moved, and drops those that no longer fit.

## Check it

The **Contact shadows and reflections** row in the [shared suite](benchmarks.md) runs the example. In an exported SDK:

```sh
blood run gallerycheck.main --release
```

| Reflections on the ball, against 40 exact rays a pixel | Mean difference |
| --- | ---: |
| Nothing moves | 23% |
| While a post moves past | 24% |
| Two frames after it stops | 23% |
| After the view turned by 23° | 32% |
| The probe alone | 33% |

| Other measurements at 160 × 90 | Result |
| --- | ---: |
| Mean error of openness, from 0 to 1 | 0.042 |
| The same without contact shadows | 0.105 |
| Rays answered on the screen, ball and floor | 74% |
| The same after the turn | 67% |
| Contact shadows, p95 | 27.4 ms |
| Reflections, p95 | 2.2 ms |
| Smoothing both, p95 | 7.8 ms |
| Blending both with the past, p95 | 4.6 ms |
| Memory for the past and the probe | 1.4 MB |

The two ways to use every core are described [with the frame crew](frame-crew.md#share-the-picture-systems). The gallery times above are from one core of a shared Linux x86-64 virtual machine.

## Limits

- The Metal renderer does not use this yet. GPU time and memory are not measured.
- Ray tracing on graphics hardware is not included. `rakt.rays` can answer exactly on the CPU.
- The screen cannot show the side of a thing that faces away. About two thirds of the rays from the ball need the probe, which does not see moving things.
- After a fast turn, reflections are little better than the probe alone.
- A reflection of a reflective surface shows it without its own reflection.
