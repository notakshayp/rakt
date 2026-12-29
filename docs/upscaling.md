# Upscaling

[Code](../engine/upscale.blood) · [Example](../examples/consumer/prism/lookout.blood) · [Check](../bench/lookout.blood)

`rakt.upscale` renders fewer pixels and builds a full picture from several frames. It also picks how many pixels to render, so that frames arrive on time. This is the CPU reference that the Metal renderer will follow.

![64 samples a pixel, a quarter of the pixels stretched, and built up in motion and at rest](evidence/upscaling.png)

From the top left: 64 samples a pixel, a frame with a quarter of the pixels stretched, the same frames built up while everything moves, and at rest.

## Use it

1. Make a `build` for the full size. It takes all its memory at once.
2. Ask `shift` where in its pixels each frame should look, and render a small frame there.
3. Fill a `Frame` with color, depth and motion. Set `react` for things without true motion, such as sparks.
4. Call `add`, then read the picture with `shown`.
5. Draw the interface on top at full size, so that text stays sharp.

Call `cut` when the camera jumps.

The size may change with every frame. `scale` picks it: `observe` takes the measured graphics time and returns the next scale. It falls at once when frames come late and rises slowly when there is room. A missing time changes nothing.

## Check it

The **Upscaling** row in the [shared suite](benchmarks.md) runs the example. In an exported SDK:

```sh
blood run lookoutcheck.main --release
```

Errors are the root mean square difference from 64 samples a pixel, from 0 to 1, at 320 × 180. A full frame with one sample a pixel has 0.043 at rest and 0.042 in motion.

| Pixels rendered | At rest | Stretched | In motion | Stretched | Flicker at rest | Stretched |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 100% | 0.012 | 0.043 | 0.029 | 0.042 | 0.001 | 0.051 |
| 56% | 0.012 | 0.037 | 0.030 | 0.036 | 0.001 | 0.053 |
| 44% | 0.012 | 0.037 | 0.031 | 0.038 | 0.002 | 0.054 |
| 25% | 0.013 | 0.042 | 0.033 | 0.041 | 0.009 | 0.055 |

| Measured | Result |
| --- | ---: |
| Error where the ball stood a moment ago, at 25% | 0.046 |
| Error in motion when the size changes every five frames | 0.031 |
| Memory before and after those changes | 4.1 MB, the same |
| Adding a frame, p95 | 13 ms, or 4 ms [on every core](frame-crew.md#share-the-picture-systems) |

The scale was tested with modelled graphics times, 1,800 frames each. No graphics hardware was measured.

| Route | Late frames | Late at full size | p95 | p99 | Changes of size | Least scale |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Heavy, 60 Hz | 3 | 1,003 | 15.5 ms | 15.9 ms | 26 | 67% |
| Light, 60 Hz | 0 | 0 | 10.9 ms | 11.1 ms | 0 | 100% |
| Heavy, 30 Hz | 3 | 1,003 | 30.9 ms | 31.8 ms | 26 | 67% |
| Light, 30 Hz | 0 | 0 | 21.8 ms | 22.2 ms | 0 | 100% |

Times are from one core of a shared Linux x86-64 virtual machine.

## CPU history filter

The CPU checks depth before filtering old colors. An exact pixel centre needs one weighted sample. A point on a row or column needs four. General motion still uses all sixteen. The four nearest colors set the clipping bounds even when some have zero weight. Four vector lanes accumulate the three color channels and age in the same order as the scalar reader.

Run `blood test --engine native --release -k rakt.upscale` at the root. The scalar comparison checks 2,475 positions including edges and adjacent representable coordinates. Another test checks all nine history fields across worker bands, scale changes and a cut.

For the [Lookout replay](../examples/consumer/prism/lookout.blood), build `blood build lookoutcheck.main --release -o lookout-check` in standalone exports of `ab75144` and the revised filter. Run each binary in a separate directory with one CPU, reversing order on alternate pairs. Compare `prism-results/lookout` and every JSON field except `add_p95_ns`.

| Input | Original p95 (ms) | Revised p95 (ms) | Faster in |
| --- | ---: | ---: | ---: |
| 320 × 180 | 11.269 | 8.609 | 2 of 4 pairs |
| 240 × 135 | 11.329 | 9.365 | 3 of 4 pairs |
| 213 × 120 | 11.092 | 7.543 | 4 of 4 pairs |
| 160 × 90 | 9.793 | 7.805 | 3 of 4 pairs |

Each entry is the median of four runs on the same logical CPU of a Linux x86-64 VM with Blood 0.0.19. Each run times adding 41 moving frames at each input size to a 320 × 180 picture. Times varied. The last pair at 160 × 90 slowed from 8.565 to 15.708 ms. All 14 PNGs per pair and all non-timing fields matched, including the 5,557,600-byte reservation. Four-core throughput and physical GPU performance remain separate measurements.

## Limits

- The Metal renderer does not use this yet, and no real graphics time drives the scale. [`rakt.kernels.rebuild`](shared-shaders.md) does the same work on a graphics device, tried on a software one.
- Pictures are softer in motion than at rest, because every frame reads the past between pixels.
- Edges of fast things show single pixels for a few frames.
- Thin things need about 20 frames to build up after a cut.
- Reflections and shadows that move over a still surface have no motion of their own, and can trail for a few frames.
