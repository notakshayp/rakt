# Replay a two-tick defect

Run `blood run rakt.bench` at a committed checkout using Blood 0.0.19. The **Reproduction windows** row writes `replay-probes.json` plus one file per fault to the run directory. In an [exported consumer](../examples/consumer) run `blood run prism.evidence_windows`. It writes the same payloads to `prism-results/replays` and prints the combined record.

The [fence game](../examples/consumer/prism/evidence_windows.blood) generates a 56-tick reference pan with a moving fence, an opaque wall and glass. It evaluates 55 pairs with no injected change. The first tick is a cut. Each planted fault is reproduced twice from tick 24 and tick 25 alone. All six serialized windows must agree exactly with their own second run.

## Read a window

[`rakt.temporal.inspect_probe`](../engine/inspection.blood) records pose, jitter, motion, surface ID, axial depth and the sampled texture decision at a probe. The fence uses pixel 1334, column 54 and row 20 in a 64 × 48 image. Each texture record contains projected footprint, tier, asset, level count, first resident level and sampled level. Intervals are null in this synthetic offline run. A cut, skip or absent device counter must never be interpreted as zero time.

Give `replay_window` the previous clean image, current control, current candidate, probe index and tolerances for camera drift, relative depth and linear light. The returned probes show the named point. The surface test covers every stable opaque pixel. The control defines which pixels survive reprojection. Valid motion and newly exposed surfaces should be clear. A stationary image is legal when its control is unchanged.

| JSON name | Change at tick 25 | Diagnostic |
| --- | --- | --- |
| hole | Opacity at the probe becomes zero | One coverage fault |
| depth | Double axial depth | One depth fault |
| mip | Sample level 3 in place of level 2 | One wrong mip |
| held | Use all RGB from tick 24 | Repeated image |
| jitter | Shift the horizontal sampling position by 0.25 px | Pose drift above 0.1 px |
| flash | Raise linear red at the probe to 16 | One light fault |

A shifted sampling position suppresses the same-pixel lighting comparison. A held image can also fail lighting checks. Invalid views, a skip, a cut across the pair, unusable thresholds or insufficient stable samples return no evidence. `failed=false` requires a valid comparison. These files test diagnostics only. A device run must supply independent presentation and resource measurements.
