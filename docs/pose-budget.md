# Pose budgets

Run `blood run rakt.bench` with Blood 0.0.19. The **Pose budgets** row in
`out/benchmarks/report.json` records four encodings of each of the courier's
seven clips and nine independent crowd runs. The runner exports the public
SDK and builds the external [Prism package](../examples/consumer/prism/pose_budget.blood).
To print the raw JSON from that exported package, run

```sh
blood build prism.pose_budget -o pose-budget
./pose-budget prism/courier.json
```

## Compare storage and error

Prism bakes the local rotation tracks to one key per 60 Hz tick, including
both ends. This is the uncompressed reference. It also measures a reduced
track, a dense quantized track and the reduced quantized track used by the
crowd. These sizes count serialized clip bytes, excluding the shared rig.
The graph currently expands keys when loading. Smaller assets alone don't
establish savings in resident memory.

[The codec](../engine/pose_codec.blood) keeps endpoints and tests each
intervening source sample against the same shortest-arc interpolation as
playback. A segment spans at most 64 key intervals. A bound applies at
input samples. Bake first to enforce the bound at every integer tick.
`max_chord` is the maximum sign-independent distance between local unit
quaternions, or `2 sin(angle / 4)`. A limit of 0.0005 corresponds to about
0.057 degrees. Compare `joint_m` over all world-space joints and
`endpoint_m` over the two wrists and heels after forward kinematics.
The checker rejects changes to root motion, marker codes or their timing.

The RMC1 layout is little endian. All indices below are byte offsets.

| Offset | Data |
| --- | --- |
| 0 | Four ASCII bytes RMC1, then u32 mode (0 for f64, 1 for quantized) |
| 8 | u64 clip ID and u64 motion group |
| 24 | Four u32 values for duration in ticks, root count, marker count and joint track count |
| 40 | Root keys each contain a u32 tick and f64 x, y, z and yaw |
| After roots | Each marker contains a u32 tick and u64 code |
| After markers | Each track starts with a u64 role and u32 key count, followed by its keys |

Each key has a u32 tick and four x, y, z, w values. Mode 1 stores each
normalized component as the nearest u16 to `32767 * (1 + x)`, with
65535 reserved. Decoding normalizes once more. The decoder checks counts,
lengths, rotation validity, ordering and the complete payload boundary.

## Compare pose work

Keep a [pose history](../engine/pose_schedule.blood) per player. Pass a
projected sphere, the current lens and the game's policy to `schedule` once
per simulation tick. Deliver returned markers to gameplay immediately.
The shared detail policy supplies hysteresis. Prism chooses 80 and 24
pixels as boundaries, with intervals of one, two or four ticks. Markers,
first and last poses, promotions, demotions, camera cuts, teleports
and important reactions force evaluation. A camera cut resets projected
size history and leaves the actor's world-space interpolation intact.
Skipped ticks hold local rotations and still advance root motion. Declare a teleport explicitly for short relocations.
Larger jumps also invalidate the previous pose automatically.

Call `render_pose` with a fractional position in the last tick. The game
retains the old foot support until its replacement marker becomes current.
It solves both legs against 40 cm treads with 6 cm risers and both wrists
against weapon sockets after interpolation. Every run reverses the camera
at ticks 11 and 19, forces upper body recoil on 10 and relocates the crowd
2.5 metres on 15. A full-rate player runs alongside each scheduled one.
Errors include any visual lag from holding a distant pose.

For each of 1, 32 and 256 rigs, the 24-tick run presents 12 frames at
30 Hz, 24 frames at 60 Hz and 30 frames on an irregular clock (`hz=0`).
The irregular clock repeats phases 3, 8, 16, 27 and 32 in eighths of a
tick over each four-tick block. `full_ns` and `scheduled_ns` total the
two sets of scheduler calls. Compare their evaluation counts as well as
time. `skin_ns / renders` gives CPU skinning time per presented rig with
84 vertices. IK and rendering still run at presentation rate. The suite
requires identical event clocks, less than a millimetre of plant slip,
penetration and grip drift, and a reduction in clip evaluations for both
crowds. Time varies with the machine.

## Why refresh on camera cuts?

[Linux x86-64 on 6ee2655](https://github.com/notakshayp/rakt/actions/runs/51523243698/job/159231797760)
ran all nine combinations. The sprint clip fell from 5,656 to 1,192 bytes.
Its maximum endpoint error from storage was 0.0249 mm. These are the
irregular-clock rows for each population before adding forced refreshes
at camera cuts.

| Rigs | Full samples | Scheduled samples | CPU ns per 84 vertices |
| ---: | ---: | ---: | ---: |
| 1 | 24 | 24 | 2,679 |
| 32 | 768 | 522 | 2,583 |
| 256 | 6,144 | 3,658 | 2,743 |

The 256-rig run had a maximum 34.24 mm joint difference after scheduling
and IK, planted slip below 0.001 mm and zero missed events. The [60 Hz replay](https://github.com/notakshayp/rakt/actions/runs/51524030195/job/159234304423)
also sampled tick 19, where the opposite swing foot was 52.32 mm behind
the full-rate pose at the camera reversal. The scheduler now refreshes
on each cut, including distant characters that stay in the same tier.
This trades up to two additional evaluations per player for tighter
tracking. The suite checks every rate against a 50 mm joint bound.

## Verify skinning on Apple silicon

Run `blood run rakt.bench -- --metal` in a Mac desktop session with a
Metal device. The separate PoseSkin app uses the existing indexed capture
API. Its [diagnostic shader](../examples/consumer/prism/pose-skin.metal)
reads float32 bind positions, weights and two offsets into a shared
palette of relative transforms. Each triangle reports one position
comparison at a distinct pixel. Readback must be green for every result
within 0.2 mm per component and red for a deliberately displaced control.
The first draw for each crowd contains the control. Three more draws use
ticks 10, 14 and 23, covering 72,828 positions. The reported `gpu_us`
measures each whole draw, including the comparison and rasterization.
The production renderer and material programs are unchanged.

The portable suite replays 48,552 positions from the same upload format
at tick 10, including three planted errors. That proves packet addressing
and the CPU reference path. Only a passing **Pose skinning on Metal** row
establishes device execution. A skipped row leaves hardware validation open.

### Apple M5 comparison

[PoseSkin on the combined export](https://github.com/notakshayp/rakt/commit/f440e952a0d5e65a1ec993c77e005bb6d465d23e) with Blood 0.0.19 verified 72,828 vertex positions and rejected all three planted errors. The [raw report](evidence/pose-skin-m5.json) comes from the same packet implementation and diagnostic shader. Each cell gives one GPU duration in microseconds.

| Rigs | Positions checked | Tick 10 | Tick 14 | Tick 23 |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 252 | 125 | 396 | 167 |
| 32 | 8,064 | 2,252 | 7,930 | 127 |
| 256 | 64,512 | 12,314 | 7,806 | 15,161 |

Timing varied across ticks, especially with 32 rigs. These three commands per size verify the skinning comparison. They do not measure sustained character rendering.
