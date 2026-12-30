# Mossfall CPU shadow inspection

The geometry inspection compared receiver depth at a subpixel projection with caster depth at the nearest shadow texel's center. A steep plane could shade itself even when nothing blocked the light. The CPU probe now evaluates the receiver plane's reciprocal depth at the sampled center. It keeps the existing bias and uses the original comparison when the light lies in the receiver plane and the slope is undefined.

Run the focused regression from the repository root with Blood 0.0.19.

```sh
blood test -k 'geometry inspection keeps a clipped sloped receiver' --engine native
blood test -k 'inspection shadow keeps a grazing blocker' --engine native
```

The first test draws the same plane through the near clipper with and without a caster in the light view. The viewport edge remains lit, the separate caster shadows the center, and the owner and depth images stay identical. The second test covers a grazing receiver, a point in front of the light near plane, and a point outside the light view.

| Native CPU control | Before | Revised |
| --- | ---: | ---: |
| Receiver pixels | 26,520 | 26,520 |
| Shadowed pixels with no caster | 1,938 | 0 |
| Shadowed pixels with a caster | 2,593 | 991 |

## Match the Mossfall poses

Follow the [portable Mossfall export](mossfall.md#inspect-the-geometry) on [main 32bda65](https://github.com/notakshayp/rakt/commit/32bda6567b5ea209014aa58b704eca755a701c1e) and on the revised commit. Run `blood run prism.mossfall --release` from each SDK export. Compare the `pose-<tick>-shadow.png`, `pose-<tick>-owners.png` and `pose-<tick>-depth.png` files under `prism-results/mossfall`. Black pixels have no receiver, white receivers are lit and dark grey receivers are shadowed.

| Tick 0 baseline | Tick 0 revised |
| --- | --- |
| ![CPU shadow mask with the original depth comparison](evidence/mossfall-cpu-shadow-before.png) | ![CPU shadow mask compared at the shadow texel center](evidence/mossfall-cpu-shadow-after.png) |

The measured Linux x86-64 comparison rerendered the six recorded route poses with the native Blood CPU rasterizer and the original scene geometry. All 24 baseline colour, shadow, owner and depth images matched the recorded route pixels. Culled and unculled colour and shadow images matched for both revisions at every pose. The revised owner and depth images matched the baseline pixel for pixel.

| Route tick | Shadowed pixels before | Shadowed pixels after | Pixels changing shadow classification |
| --- | ---: | ---: | ---: |
| 0 | 12,090 | 10,970 | 2,044 |
| 420 | 42,558 | 42,602 | 274 |
| 564 | 24,264 | 23,952 | 380 |
| 775 | 20,086 | 19,521 | 839 |
| 825 | 21,206 | 20,593 | 907 |
| 1079 | 15,968 | 15,525 | 653 |

These are CPU diagnostic maps for [#3](https://github.com/notakshayp/rakt/issues/3). Foreground Metal rendering and frame pacing require a separate device run.
