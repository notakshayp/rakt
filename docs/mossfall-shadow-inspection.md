# Mossfall CPU shadow inspection

The geometry inspection compared receiver depth at a subpixel projection with caster depth at the nearest shadow texel's center. A steep plane could shade itself even when nothing blocked the light. The CPU probe now evaluates the receiver plane's reciprocal depth at the sampled center. It keeps the existing bias and uses the receiver's own depth when the slope is undefined or the tap intersects outside the valid near-plane range.

Run the focused regression from the repository root with Blood 0.0.19.

```sh
blood test -k 'geometry inspection keeps a clipped sloped receiver' --engine native
blood test -k 'inspection shadow keeps a grazing blocker' --engine native
```

The first test draws the same plane through the near clipper with and without a caster in the light view. The viewport edge remains lit, the separate caster shadows the center, and the owner and depth images stay identical. The second test covers the grazing receiver, its 1 mm offset, a point in front of the light near plane, and a point outside the light view. With the offset assertion added to [the first correction](https://github.com/notakshayp/rakt/commit/cfa3c1b3198ed07945a38295e83d4443985bea54), the native test failed at the offset. Both focused tests passed with the depth range check. [Native run](https://github.com/notakshayp/rakt/actions/runs/52776963542/job/163355822820)

| Native CPU control | Before | First correction |
| --- | ---: | ---: |
| Receiver pixels | 26,520 | 26,520 |
| Shadowed pixels with no caster | 1,938 | 0 |
| Shadowed pixels with a caster | 2,593 | 991 |

## Match the Mossfall poses

Follow the [portable Mossfall export](mossfall.md#inspect-the-geometry) on [main 32bda65](https://github.com/notakshayp/rakt/commit/32bda6567b5ea209014aa58b704eca755a701c1e) and on the revised commit. Run `blood run prism.mossfall --release` from each SDK export. Compare the `pose-<tick>-shadow.png`, `pose-<tick>-owners.png` and `pose-<tick>-depth.png` files under `prism-results/mossfall`. Black pixels have no receiver, white receivers are lit and dark grey receivers are shadowed.

| Tick 0 baseline | Tick 0 revised |
| --- | --- |
| ![CPU shadow mask with the original depth comparison](evidence/mossfall-cpu-shadow-before.png) | ![CPU shadow mask compared at the shadow texel center](evidence/mossfall-cpu-shadow-after.png) |

The measured Linux x86-64 comparison used the native Blood CPU rasterizer and the original scene geometry. All 24 original baseline colour, shadow, owner and depth images matched the recorded route pixels. The final check reran the complete 1,080-tick route on both revisions of the correction. It matched culled and unculled colour at all six poses and verified identical pose, owner, depth, material, normal and detail data. The final owner and depth images also matched the original baseline. The depth range check restored 121 shadow pixels across the five poses where it changed output. [Paired CPU captures and verification](https://github.com/notakshayp/rakt/actions/runs/52776963542)

| Route tick | Shadowed pixels before | Shadowed pixels after | Pixels changing shadow classification |
| --- | ---: | ---: | ---: |
| 0 | 12,090 | 11,020 | 1,994 |
| 420 | 42,558 | 42,603 | 273 |
| 564 | 24,264 | 23,957 | 375 |
| 775 | 20,086 | 19,545 | 815 |
| 825 | 21,206 | 20,634 | 866 |
| 1079 | 15,968 | 15,525 | 653 |

These are CPU diagnostic maps for [#3](https://github.com/notakshayp/rakt/issues/3). Foreground Metal rendering and frame pacing require a separate device run.
