# Choose Valley's first render preset

Part of [#328](https://github.com/notakshayp/rakt/issues/328). Valley checks the target budget for its opening camera and shadow view before building the world or rendering the first frame. It chooses the highest authored preset that fits. A startup budget of 1,843,199 bytes refuses the frame before building the scene. The preferred preset is accepted when the budget equals its full demand.

| Previous first frame | First frame with preset selection |
| --- | --- |
| ![Valley opening grove with render tier 0](evidence/valley-start-before.png) | ![Valley opening grove with render tier 1](evidence/valley-start-after.png) |

These are direct engine captures from Linux x86-64 at Valley tick 0. Both use the same camera and are sampled on the same 320 × 180 diagnostic grid. The internal camera and shadow targets are each 640 × 360 before and 320 × 180 after the change.

Use Blood 0.0.19 in the [exported consumer](entities.md#play-and-inspect). At baseline [c2918a8](https://github.com/notakshayp/rakt/commit/c2918a87f52c200f0e263662cef9b9675edd9679) the first row of `valley_costs` uses the default preset. Its tick-0 PNG is `prism-results/quality/30-fixed-0.png`. At this revision, the first draw in `valley_start` applies the target limit, reports the measured bytes and writes `prism-results/valley-start/first.png`.

```sh
blood run prism.valley_costs --release
blood run prism.valley_start --release
```

| Tick 0, budget of 5,500,000 bytes | Baseline | Preset selection |
| --- | ---: | ---: |
| Render and detail tiers | 0 and 0 | 1 and 1 |
| Camera target width | 640 px | 320 px |
| Allocated target payload | 7,372,800 B | 1,843,200 B |
| Collision object and ray fraction | 2 at 0.5875 | 2 at 0.5875 |

The selected preset's preflight estimate matches the combined RGB, reciprocal depth and object buffers actually allocated for the camera and shadow draws. The shared benchmark archives `valley-start.png` alongside the reference `quality-30-fixed-0.png`. The separate [640-frame reference and adaptive comparison](valley.md) still exercises the original first-frame pressure.

This startup example checks CPU target memory for one scene. Device speed, native GPU timing, interactive settings and the timed startup test remain open in #328.

## Reach a third authored starter preset

A port can add a middle preset that reduces the effects while keeping the same camera and shadow target sizes. In the three-tier Valley control, the first two presets each need 7,372,800 B against a 5,500,000 B cap. The third needs 1,843,200 B. Startup checks the paired render and detail tiers in order until one fits or the authored pairs end.

Run both checks in the exported consumer with Blood 0.0.19.

```sh
blood run prism.valley_start --release
blood run prism.valley_starter_ladder --release
cmp prism-results/valley-start/first.png prism-results/valley-start/ladder.png
```

For the baseline, export the consumer at [f850faa](https://github.com/notakshayp/rakt/commit/f850faa94afe6d95674f062e87113f22441c0320). Append `valley_three_tiers` and `valley_starter_ladder` from the updated `prism/valley_start.blood` to the baseline copy of that file. Keep the baseline `valley_start_preset` and run the ladder command.

| Native Linux x86-64, three authored presets | Original selector | Current selector |
| --- | --- | --- |
| Exit and first frame | 1, no first frame | 0, first frame at tick 0 |
| Render and detail tiers | — | 2 and 2 |
| Camera width and measured targets | — | 320 px and 1,843,200 B |
| Collision object and fraction | — | 2 at 0.5875 |

The current run still refuses a budget one byte below the minimum target demand. The two-tier startup JSON and PNG matched the baseline byte for byte, and the three-tier startup wrote the same [CPU PNG](evidence/valley-start-after.png). The shared **Valley starter ladder** row checks that match and the identical collision. The probe measures first-frame target memory with the software renderer.
