# Find a slow job at a camera pose

[Recorded Metal run](evidence/prism-trace.json) · [Editor timeline](evidence/prism-timeline.svg) · [Recorder and selector](../engine/frame_trace.blood) · [Prism probe](../examples/consumer/prism/profile.blood)

Two frames looked slow for different reasons. The post in frame 2 uploaded **8,389,008 bytes**, up from 528 in frame 1. It was outside the camera frustum, but the mirror still drew its 36 indices. Frame 3 uploaded the original 528 bytes and drew the same objects. Its reflection pass grew from 641,125 to 3,140,333 ns.

![Six matched frames with upload, reflection and camera spans](evidence/prism-timeline.svg)

## Compare the same pose

From a built checkout, either CLI entry works. Open the SVG directly or in an editor preview. Hover over a job to inspect its counters and object bindings. Grey tracks show the common wall scale, with bar positions measured from each frame's start.

```sh
file=docs/evidence/prism-trace.json
./rakt profile "$file" '{"frame":2,"baseline":1,"exclude_wait":true}'
./rakt profile "$file" '{"frame":3,"baseline":1,"exclude_wait":true}'
./rakt profile "$file" '{"job":"upload","asset":102,"object":2,"tick":0}'
./rakt timeline "$file" > timeline.svg
echo '{"name":"frame_profile","arguments":{"sample":{"frame":3,"baseline":1,"exclude_wait":true}}}' | ./rakt session --json
```

The first two calls return these selections alongside the full current and baseline timelines. Both replay `prism-post`, seed 0, tick 0, camera at (0, 2, 0) with pitch −0.6 radians.

| Frame | Job | Wall ns | Baseline ns | Change ns |
| --- | --- | ---: | ---: | ---: |
| 2 | upload | 3,735,875 | 34,375 | +3,701,500 |
| 3 | reflection | 3,140,333 | 641,125 | +2,499,208 |

Omit the query or use `{}` to select the longest recorded job. Filters combine. An object and asset must refer to the same candidate or upload. Both draws and culls are searchable. A baseline matches by job name, tick and all camera fields. The largest signed difference wins, with the earliest match breaking ties. A negative change means the selected span was faster. Missing jobs, different poses and the baseline itself cannot compete.

By default the comparison includes presentation stalls. Set `exclude_wait` to subtract only measured drawable acquisition from each ranked span. In frame 1 the camera took 2,534,042 ns including 2,273,999 ns inside `nextDrawable`. Wall time remains in the timeline. This option helps distinguish a longer reflection from waiting for an available drawable.

For MCP, call `frame_profile` with the same query under `sample`. The returned `profile` matches the CLI JSON. The host reads only the fixed `docs/evidence/prism-trace.json` file at startup under the project root (regular file, up to 65,536 bytes). Restart to refresh. Requests take no paths and never advance simulation. Invalid arguments, unavailable traces and empty matches return `invalid_arguments`, `trace_unavailable` and `no_match`, respectively. The CLI reads a caller-selected report up to 1 MiB. The historical courtyard reports still use [trace](agent.md#inspect-a-slow-frame).

## Record in a game

1. Create a `rakt.timing.Recording` with a game replay identifier, seed and ordered `FrameProfile` rows. Give each row a unique increasing ID, tick, camera, elapsed ns and optional process peak RSS and live geometry bytes.
2. Take a frame start with `std.sys.Clock.now()`. Call `rakt.timing.start_job(enabled)` immediately before work. Only when enabled, call `finish_job(frame_start,mark,name)` immediately after it. Append the returned `Work` to the frame after attaching any evidence. Sample counters before constructing metadata. Each job name must be unique within a frame. Names and rejection reasons use 1–48 lowercase letters, digits, underscores or hyphens.
3. For a transfer attach an `Upload` with object ID, asset ID and measured upload bytes. For each pass attach the game bindings for the submitted indices and the candidates rejected by that view. Set a reason for every rejected candidate. Use positive IDs. The engine keeps no private asset registry.
4. With `Renderer.profile` enabled, synchronous `rakt.mac.offscreen_chunks` and `present_chunks` return a `ChunkFrame` with optional `gpu` command timestamps. The latter also times drawable acquisition. Pass `false` for offscreen readback to exclude CPU image transfer and PNG encoding. This path honors indexed queue admission.
5. Call `valid_recording` before querying `select_job(recording,filter)`. The serial format accepts up to 4,096 frames, 64 nonoverlapping jobs per frame and 4,096 candidates per job. Export a JSON object with `ok` set to true and `recording` set to the encoded recording. See the [standalone Metal caller](../examples/consumer/prism/profile_gpu.blood).

Unknowns appear as JSON null, including GPU and wait clocks in portable runs. GPU timestamps share a command clock, independent of CPU offsets. They overlap synchronous wall spans. The allocation count and bytes are cumulative Blood heap deltas during a serial job, excluding downstream trace metadata. Process peak RSS includes the runtime and retains earlier peaks. Geometry residency counts logical live payloads. Neither measures per-object GPU memory. The draw list identifies contributors to a pass and cannot apportion that command's time among them.

## Reproduce the measurements

Run `blood run rakt.bench` on the committed revision, or add `-- --metal` on an Apple Silicon desktop for a new GPU run. The portable check recomputes the recorded Metal rankings, checks the timeline byte for byte and measures the independent CPU consumer. To run just the portable game, use Blood 0.0.19 from the repository root.

```sh
stage=$(mktemp -d)
git archive HEAD examples/consumer | tar -xf - -C "$stage"
root="$stage/examples/consumer"
git archive HEAD LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal | tar -xf - -C "$root/kit"
cd "$root"
blood check
blood test
blood run prism.trace
```

Each of 100 rounds alternates between two camera poses. At a fixed pose, draw the control, replace only the post buffer with a padded copy, then restore it and increase only reflection work. The upload preserves all indices and bounds. Metal increases the reflected target from 320 × 180 to 4,096 × 2,304, including target allocation, culling, encoding and synchronous completion. The camera stays at 320 × 180. Portable runs perform the real packed-mesh validation and store update, then increase reflection queries from 1 to 256. They do not submit GPU work.

Each case runs twice, reversing enabled and disabled order on alternate rounds. The disabled path skips job counters, bindings, GPU timestamp reads and peak-memory sampling. Both paths take the same outer clock. Trace serialization and offline comparisons happen after timing. Metal warms up for four additional rounds, then issues 600 presentations with display sync off. These are submission and completion timings. They cannot establish scanout latency.

The report saves both sets of raw frame durations and all enabled job triplets (upload, reflection, camera) with drawable waits. Only the first two rounds keep full object metadata. The shared suite recomputes nearest-rank percentiles and both matched rankings from the raw samples. It requires at least 90 correct positive changes per injection after removing measured waits. This is a fixture reliability check, with no machine-specific speed limit.

## Measured Metal result

The [standalone run](evidence/prism-trace.json) used [6cc6099](https://github.com/notakshayp/rakt/commit/6cc6099) on macOS arm64 with Blood 0.0.19. All three cases reached a process peak of 112,361,472 bytes. All 600 traced render commands had start and end timestamps.

| Case | Enabled p50 / p95 / p99 (ns) | Disabled p50 / p95 / p99 (ns) | Enabled minus disabled p50 (ns) | Correct with waits | Correct excluding waits |
| --- | ---: | ---: | ---: | ---: | ---: |
| Control | 1,501,500 / 11,888,834 / 13,159,959 | 1,327,667 / 11,653,917 / 13,832,917 | +173,833 | — | — |
| Upload | 6,349,458 / 13,422,708 / 24,792,875 | 6,057,250 / 14,327,875 / 20,569,250 | +292,208 | 89/100 | 100/100 |
| Reflection | 5,470,375 / 10,970,666 / 21,646,709 | 5,828,791 / 11,082,708 / 18,819,583 | −358,416 | 97/100 | 100/100 |

The paired frame durations include variable display waits. The negative reflection delta is consistent with run noise. It does not establish a speedup from tracing.

## Integration replay and misses

The [second recording](evidence/prism-trace-integrated.json) comes from [bf780bc](https://github.com/notakshayp/rakt/commit/bf780bcd6225d0965e230f56bc294a8574719ef6) on macOS arm64, using the same independent game and Blood 0.0.19. Peak process RSS was 114,229,248 bytes. All 600 render commands had GPU intervals. The suite recomputes both recordings independently.

| Case | Enabled p50 / p95 / p99 (ns) | Disabled p50 / p95 / p99 (ns) | Enabled minus disabled p50 (ns) | Correct with waits | Correct excluding waits |
| --- | ---: | ---: | ---: | ---: | ---: |
| Control | 1,270,375 / 8,517,917 / 11,302,250 | 2,137,000 / 11,558,792 / 14,597,042 | −866,625 | — | — |
| Upload | 4,507,292 / 10,282,958 / 11,834,667 | 4,668,250 / 10,185,875 / 11,938,041 | −160,958 | 90/100 | 92/100 |
| Reflection | 5,295,041 / 9,899,042 / 13,806,125 | 5,491,333 / 10,203,250 / 12,422,042 | −196,292 | 95/100 | 99/100 |

All 100 large uploads took longer than their matched controls. The smallest increase was 2,160,584 ns and the median increase was 2,394,333 ns. After subtracting drawable waits, five of those frames had a still larger reflection increase and three had a larger camera increase. In reflection round 65 all three measured jobs were faster than the paired control, so the benchmark counted a miss. Negative median differences include run-to-run variability.

Inspect the first upload miss in the CLI.

```sh
file=docs/evidence/prism-trace-integrated.json
./rakt profile "$file" '{"frame":2,"baseline":1,"exclude_wait":true}'
./rakt profile "$file" '{"frame":2,"baseline":1,"job":"upload","asset":102}'
```

The first query selects reflection at +4,277,500 ns. Camera grew by 2,979,999 ns after wait removal. The second query isolates the post transfer at +2,197,292 ns. Use the ranking to locate the largest measured change, then inspect object bindings and byte counts before drawing a causal conclusion. The fixed MCP report and editor SVG continue to use the first recording.
