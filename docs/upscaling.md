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

## Limits

- The Metal renderer does not use this yet, and no real graphics time drives the scale. [`rakt.kernels.rebuild`](shared-shaders.md) does the same work on a graphics device, tried on a software one.
- Pictures are softer in motion than at rest, because every frame reads the past between pixels.
- Edges of fast things show single pixels for a few frames.
- Thin things need about 20 frames to build up after a cut.
- Reflections and shadows that move over a still surface have no motion of their own, and can trail for a few frames.
