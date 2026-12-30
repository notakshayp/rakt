# Hot paths

[Benchmark](../examples/consumer/prism/hotpaths.blood) · [Solver](../engine/physics_crowd.blood) · [Skinning](../engine/motion_pose.blood)

The systems every game runs each frame should not allocate once they reach working size. The **Hot paths** row in the [shared suite](benchmarks.md) measures eleven of them on the CPU and fails if any one allocates in its measured frames. In an exported SDK, run `blood run prism.hotpaths --release`.

## Before and after

Each system warms up, then runs 240 measured frames. Values are the median of five interleaved runs of f633d4b and this change on one Linux x86-64 virtual machine, in release builds. Lower rank costs more. Counts are per frame.

| Rank | System and work | p50 ms | p95 ms | p99 ms | Allocations | Bytes |
| ---: | --- | ---: | ---: | ---: | ---: | ---: |
| 1 | Spheres, 400 awake spheres | 1.966 → 1.262 | 2.410 → 1.582 | 2.552 → 1.624 | 93 → 0 | 2,543,397 → 0 |
| 2 | Particles, 74,000 live particles | 1.962 → 1.205 | 2.791 → 1.838 | 3.221 → 2.095 | 1 → 0 | 30,729 → 0 |
| 3 | Skinning, 21,504 vertices | 1.063 → 0.264 | 1.306 → 0.312 | 1.439 → 0.375 | 1,536 → 0 | 3,108,864 → 0 |
| 4 | Crates, 100 awake crates | 0.518 → 0.292 | 0.775 → 0.331 | 0.810 → 0.351 | 5,264 → 0 | 2,035,180 → 0 |
| 5 | Mixing, 16 voices, 800 samples | 0.140 → 0.147 | 0.158 → 0.166 | 0.171 → 0.200 | 1 → 0 | 12,808 → 0 |
| 6 | Animation, 256 players sampled and posed | 0.130 → 0.108 | 0.152 → 0.124 | 0.167 → 0.135 | 1,088 → 0 | 612,693 → 0 |
| 7 | Culling, 10,000 bounds | 0.053 → 0.055 | 0.064 → 0.066 | 0.070 → 0.078 | 0 → 0 | 0 → 0 |

Culling was already free of allocations and is unchanged. Mixing lost its allocation but not its cost. Treat small differences in either as noise.

## What changed

- **Contacts.** A step no longer copies the world. It keeps the previous state in reused buffers and restores it if the step is refused. Overlapping solids are measured along their least axis first, so a resting box needs no closest-point search. The solver reads velocity, spin and mass from a compact list, skips contacts whose impulse did not change, and never turns a ball with a push through its centre.
- **Skinning.** `palette` turns each joint into one matrix. `skin_mesh` checks vertices once. `skin_into` blends two matrices and transforms with four SIMD lanes. `skin` stays as the scalar reference, and a test bounds the difference below 10⁻¹² m.
- **Particles.** Contact depends on height alone. Skip the sideways samples, and skip the vertical jitter while no jitter could reach the floor.
- **Animation.** Sampling writes into the player's own pose and finds its key by bisection.

## Reuse storage in a game

Keep one list per system and pass it every frame. The original calls still return a new list.

| Allocates | Reuses |
| --- | --- |
| `rakt.motion.world` | `world_into(rig,pose,mut list)` |
| `rakt.motion.skin` | `palette(bind,posed,mut bones)`, then `skin_into(bones,mesh,mut list)` |
| `rakt.motion.advance` | `advance_into(graph,mut player,cadence,mut markers)` |
| `rakt.particles.drain` | `drain_into(mut system,mut page)` |
| `rakt.acoustics.render` | `render_into(mut mixer,geometry,ear,count,mut block)` |

Physics reuses its own storage and needs no change. A world still allocates while its contact lists grow. Worlds with links allocate a few lists per substep. `contacts`, `links` and `debug_shapes` return new lists when called. These figures cover CPU work only.

## Catch a regression

Two checks run every night on main and before a release. Pull request authors run both on their own machine and post the results. See [when each suite runs](benchmarks.md#when-each-suite-runs).

1. **Reviewed baselines** runs in the shared suite on Linux and macOS. [The file](../bench/baselines.json) lists counters such as draws, triangles, uploaded bytes and allocations with the most each may reach. They depend on the work and not on the machine, so one unit over the ceiling fails and names the counter. A missing counter also fails. Lower a ceiling when a change improves it. Raise one only in a reviewed change that explains why.
2. **Speed against the base revision** runs on Linux in its own **speed** job, so both versions share one machine. The nightly base is the last main revision that passed. Reproduce it from a committed checkout with `blood run rakt.compare -- HEAD^1`, or name any revision.

The speed check builds the hot path benchmark from both revisions. It runs one system at a time, old and new back to back, in twelve pairs of alternating order. Each run contributes its fastest tenth of frames, because other work on the host can only add time.

| Result | Rule | Fails |
| --- | --- | --- |
| Slower | At least 10% slower in the middle pair, and at least 5% slower in all but the two best pairs | Yes |
| Allocates | The largest measured allocation count or allocated byte total exceeds its base counterpart | Yes |
| Unclear | A middle slowdown that does not repeat, or pairs that disagree by more than 25% | No. It makes no claim |
| Steady, Faster | Everything else | No |

Both sides build with `--lto full`. A plain `--release` build splits the program into units, and adding an unrelated file can move the split. Importing models did that: contacts between 400 spheres ran 1.17 times slower with no change to the physics source, and 1.02 times with `--lto full`. Build games with `--lto full` for steadier speed.

A change below 10% can pass unnoticed, so several small slowdowns can add up. Compare with an older revision to check for that.

The allocation columns show the maximum count and total allocated bytes observed in one 240-frame sample on each revision. Each maximum is calculated separately. Allocated bytes measure heap traffic during the timed work.

Prove the alarm works with `blood run rakt.compare -- HEAD --plant slow`, which gives skinning about 20% more work, and `--plant alloc`, which allocates once in 240 frames. Both must exit 1. Comparing `HEAD` with itself must exit 0.

The same commands work in PowerShell on Windows with the [Windows toolchain](windows.md#what-you-need). Both revisions are exported below `out/c` there, because short paths matter more. The command refuses a checkout whose exported source would be longer than 70 UTF-16 units, so clone to at most 50 characters. Every host writes `out/compare/report.md`.

One trial on a shared four-core Linux virtual machine compared this revision with itself.

| Runs | Planted | Exit 1 | Skinning, new / old |
| ---: | --- | ---: | --- |
| 10 | Nothing | 0 | Not flagged |
| 5 | About 20% more skinning work | 5 | 1.202 to 1.204 |
| 1 | One allocation in 240 frames | 1 | 1.000 |

Clean runs reported between zero and five of the first seven systems as unclear, depending on how busy the host was. An unclear system is not checked for speed in that run. A system that the base revision does not have is listed as new.

### Run the comparison with an archive size limit

Use a disposable Linux checkout and Blood 0.0.19. Build the comparator before applying a 128 MiB per-file limit in Bash, then compare the same committed revision on both sides.

```sh
mkdir -p out
blood build rakt.compare --release -o out/compare-probe
(ulimit -f 131072; ./out/compare-probe HEAD)
```

The [native check](https://github.com/notakshayp/rakt/actions/runs/52785996807/job/163386752912) ran the previous comparator on [4f4126b](https://github.com/notakshayp/rakt/commit/4f4126bec5d33bac6f8dc36fc8bfcef0cfa259c7) and the revised comparator on the same SDK inputs. The full Git archive was 180,756,480 bytes. The 128 MiB limit stopped the archive, giving exit 2 and leaving a 134,217,728-byte partial file.

The revised comparator exports the 11,253,760-byte SDK archive and discards it after extraction. It completes all 11 native comparisons with exit 0. Every timing verdict was steady and every workload recorded zero heap allocations. The selected files match the previous export byte for byte. A 4 MiB limit still exits 2, a missing last Spheres sample still exits 1, and the historical Metal courtyard revision still skips. The comparator keeps the report and clears its run directory in each case. These are Linux comparison results for [#327](https://github.com/notakshayp/rakt/issues/327).

## Incomplete comparisons

Use the following check with Blood 0.0.19. It asks for an unused system index in the new build on the last Spheres pair, after eleven complete pairs.

```sh
blood run rakt.compare -- HEAD --plant missing
```

Expect exit 1 and the following message. The report under `out/compare/report.md` also marks the run incomplete. No partial Spheres median is published.

```text
Missing or invalid new result for Spheres in pair 12
```

Each sample must have one named row, 240 measured frames, a positive integer `work` and `p10_ns`, and nonnegative integer `allocations` and `bytes` counters. The runner rejects a failed process, a malformed reply, a missing system or a changed name before computing a median. Both builds must send a successful empty array to finish. The [shared check](benchmarks.md) also verifies that the fastest tenth is no higher than the median.

New systems may follow the last base system. For example, if the base stops after Spheres and the new revision also has Crates and Animation, the report marks both additions as new. If the base skips Crates and then reports Animation, the earlier empty reply hid a missing sample. The run fails at index 2. Returning the same system at two indices also fails.

Exercise the list, row and pair checks without timing any game code.

```sh
blood test -k 'the speed comparison' -k 'the speed verdict' -k 'shared speed check' -k 'hot path claims'
```

![A missing system and a missing final pair](evidence/comparison-coverage.png)

A control based on `6c8b7b2` made the second system return exit 1. The earlier command returned success after showing only Spheres. The fixed runner rejected the same control at system 1. The numbers are zero-based system indices and one-based pair numbers.

## Limits of the comparison

The two builds must report the same workload count for each shared system. Every measured run must match that count. A changed count produces an incomplete comparison before reporting a ratio for that system. This catches changes in sample size, while the benchmark author still has to keep the workload definition comparable. The shared suite checks minimum workload counts and the expected list of systems. Older revisions without a comparable hot-path program still produce an explicit skip. An unclear ratio is inconclusive even when the sample is complete.

For [#327](https://github.com/notakshayp/rakt/issues/327), start from a disposable checkout with Blood 0.0.19. Change the spheres count in `examples/consumer/prism/hotpaths.blood` from 400 to 600, leave the engine unchanged and commit the control. Run `blood run rakt.compare -- HEAD^1` from the repository root. On Linux x86-64 with [5f92f8c](https://github.com/notakshayp/rakt/commit/5f92f8cb21d9b7bd59ad8ac99469b3201a04ac65), the actual CPU runs produced a 1.609× ratio and a slower verdict. With the workload check, the command exits 1 with `Different workload for Spheres at system 0: 400 and 600`, and the report carries no Spheres ratio. This control checks which sampled measurements the comparison accepts. It measures no device or display timing.

### Detect a larger allocation

In a disposable checkout with Blood 0.0.19, call only `hot_skinning` at system index zero in `prism.hotpaths`. Keep the usual empty response at higher indices. In `hot_skinning`, remove `plant == "alloc" &&` from the allocation condition so frame 100 always allocates. Commit the fixture with the existing `Vec.filled<u64>(4,t)`. Change only `4` to `256` and commit again. Then compare the two fixture revisions.

```sh
blood run rakt.compare -- HEAD^1
```

The native Linux x86-64 samples both ran 21,504 skinned vertices for 240 measured frames with identical result checks. Both allocated once. Changing the size increased the measured total from 40 to 2,056 bytes. The comparator from [41aef92](https://github.com/notakshayp/rakt/commit/41aef926744a0ccc3f0304c9e7c97c8add2f1b55) reported a steady timing ratio and exited 0. The revised report shows `1 → 1` allocations and `40 → 2056` allocated bytes, and exits 1 with an `allocates` verdict. Comparing the second fixture revision with itself reports `2056 → 2056` bytes and exits 0. This checks allocation evidence and uses CPU measurements. [Issue #327](https://github.com/notakshayp/rakt/issues/327)
