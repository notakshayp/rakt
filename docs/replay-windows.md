# Replay a two-tick defect

Run `blood run rakt.bench` at a committed checkout using Blood 0.0.19. The **Reproduction windows** row writes `replay-probes.json` plus one file per fault to the run directory. In an [exported consumer](../examples/consumer) run `blood run prism.evidence_windows --release`. It writes the same payloads to `prism-results/replays` and prints the combined record.

The [fence game](../examples/consumer/prism/evidence_windows.blood) generates a 56-tick reference pan with a moving fence, an opaque wall and glass. It evaluates 55 pairs with no injected change. The first tick is a cut. Each of the seven planted faults is reproduced twice from tick 24 and tick 25 alone. Each serialized window must agree exactly with its own second run.

## Read a window

[`rakt.temporal.inspect_probe`](../engine/inspection.blood) records pose, jitter, motion, surface ID, axial depth and the sampled texture decision at a probe. The fence uses pixel 1334, column 54 and row 20 in a 64 × 48 image. Each texture record contains projected footprint, tier, asset, level count, first resident level and sampled level. Intervals are null in this synthetic offline run. A cut, skip or absent device counter must never be interpreted as zero time.

Give `replay_window` the previous clean image, current control, current candidate, probe index and tolerances for camera drift, relative depth and linear light. The index selects a probe in the current control. The previous and candidate views look up that same framebuffer pixel, even if their probe lists put it at different indices. When the current views have matching camera projections, near planes and sampling offsets, the surface test covers every stable opaque pixel. The control defines which pixels survive reprojection. Valid motion and newly exposed surfaces should be clear. A stationary image is legal when its control is unchanged.

| JSON name | Change at tick 25 | Diagnostic |
| --- | --- | --- |
| hole | Opacity at the probe becomes zero | One coverage fault |
| depth | Double axial depth | One depth fault |
| mip | Sample level 3 in place of level 2 | One wrong mip |
| held | Use all RGB from tick 24 | Repeated image |
| jitter | Shift the horizontal sampling position by 0.25 px | Pose drift above 0.1 px |
| flash | Raise linear red at the probe to 16 | One light fault |
| motion | Keep the rendered sample and set its X motion to zero | One motion fault |

A valid window with unmatched current views preserves the route and probe evidence and reports `surfaces=null` and zero comparable mip probes. The `subpixel` control rerenders tick 25 at a 0.0625 px offset and reports one different sampled mip. With a 0.1 px drift threshold, the window reports `window=true`, `jitter=false`, `failed=false`, `surfaces=false`, `comparable=0` and `wrong_mip=0`. Changing the recorded footprint also keeps the window and both probe records, marked by `footprint_window=true`. A second control adds a valid candidate probe and retains the shifted window with `probe_count_window=true`. Mip parity requires comparable probes. Coverage, depth and light require surface evidence.

Inserting a probe for pixel 1333 before the selected pixel in the prior and candidate lists leaves both `named_prior_pixel` and `named_actual_pixel` at 1334. The earlier implementation substituted pixel 1333 in both records. Removing the candidate record for pixel 1334 now yields `missing_probe_window=false` and `missing_probe_route=true`. Call `check_route_pair` for the route verdict when a named probe is unavailable.

### Check a stationary sampling phase

For [#67](https://github.com/notakshayp/rakt/issues/67), `stationary_phase` renders the fence three times with zero layer motion and a fixed camera. The prior image at tick 2 and the candidate at tick 3 use an X sample offset of 0 px. The tick 3 control uses 0.0625 px. The candidate renders the same colors as the prior image. The control differs, so the previous route check reported a repeat and requested replay from tick 2 even though the 0.0625 px drift was within tolerance.

```sh
blood run prism.evidence_windows --release | jq '{ok, phase: (.stationary_phase | {failed, surfaces, route: (.route | {stable, drift_px, jitter, repeated, replay_from})}), held: (.windows[3] | {failed, route: (.route | {repeated, replay_from})})}'
```

The phase window keeps 2,904 stable samples and `drift_px=0.0625`. It reports `failed=false`, `jitter=false`, `repeated=false`, `surfaces=null` and `replay_from=null`. A false `repeated` flag in an unaligned window leaves held color unverified. The independently seeded hold at matched sample positions still reports `failed=true`, `repeated=true` and `replay_from=24`. This is a CPU-rendered diagnostic fixture with null presentation intervals.

### Catch a held frame during a rail reveal

The stationary fence renders tick 2 at a Y sample offset of 0 px and tick 3 at 0.375 px. At tick 3 the lower rail reveals part of the wall and panel. The fault keeps the current camera, sample offset, depth and surface IDs while retaining the RGB from tick 2.

```sh
blood run prism.evidence_windows --release > windows.json
jq '.rail_reveal | {changed_pixels, revealed_pixels, clean, unchanged, repeated: .held.route.repeated, replay_from: .held.route.replay_from, stable: .held.route.stable, failed: .held.failed}' windows.json
```

For the before run, export the SDK from [4f4126b](https://github.com/notakshayp/rakt/commit/4f4126bec5d33bac6f8dc36fc8bfcef0cfa259c7) and copy the current `prism/evidence_windows.blood` into that export. All 54 RGB changes belong to newly revealed pixels. The earlier route check left the held image unflagged because its 2,850 stable pixels were unchanged. The revised check reports `repeated=true`, `replay_from=2` and `failed=true`. The independently rendered tick 3 control passes, the stationary repeat at the same sample offset stays legal, and all stable-surface fault counts stay zero. Both runs use the Blood CPU renderer and supplied sample offsets. The window records no device timings.

The [native before-and-after run](https://github.com/notakshayp/rakt/actions/runs/52777440757/job/163357458569) checked all 141,281 clean sequence comparisons. It also verified byte-identical output across the eight earlier replay files.

### Check camera drift after translating the origin

The same CPU-rendered fence depth and stable pixels feed three lens comparisons for [#67](https://github.com/notakshayp/rakt/issues/67). Add 0.25 reference pixels to the reported focal length at the local origin and again with both eyes translated east by 2⁴⁴ m. At the distant origin, the earlier projection rounded reconstructed world positions before measuring their drift and crossed the 0.05 output-pixel threshold. Projecting relative to the control eye gives 0.0460477941 px at both origins. A one-reference-pixel focal change still gives 0.1841911765 px and requests replay from frame 24.

```sh
blood run prism.evidence_windows --release | jq '{ok, origins: (.drift_origins | map_values({stable, drift_px, jitter, replay_from}))}'
```

The earlier diagnostic reported 0.0525390625 px and requested frame 24 at the distant origin. All three comparisons use 2,424 stable pixels. The six injected faults and the 56-frame clean trace are unchanged. The translated coordinates are a numerical stress test with supplied camera poses and no device timing.

### Check timing at a segment start

A cut frame starts a new segment and has no incoming `interval_us`. It can be the prior view for the next pair. The next frame can carry a measured interval within that segment. The route verdict and replay window both reject a cut view with a recorded incoming interval.

```sh
blood test --engine native --release --show-output -k 'route diagnostics agree'
```

The fixture uses a 16,000 µs next-frame interval. Both verdicts accept the clean pair. Adding a 500 µs incoming interval to the prior cut makes `malformed_route`, `malformed_window` and `malformed_probe` all false. With the earlier route validator, the same fixture printed `malformed_route=true` and failed. Clearing the cut accepts the 500 µs interval in the continuous control. These are supplied timestamps, with no device measurement.

A held image can also fail lighting checks. Invalid views, a skip, a cut across the pair, unusable thresholds or insufficient stable samples return no evidence. The offline CPU-rendered fence and injected offset test diagnostics. A device run must supply independent presentation and resource measurements.

### Read a receipt with unavailable motion

For [#67](https://github.com/notakshayp/rakt/issues/67), the same rendered fence window carries nonfinite motion on the candidate probe with its input validity bit still set. Earlier exports wrote null components and advertised valid motion. The typed replay-window reader could not load those numeric fields.

```sh
blood run prism.evidence_windows --release | jq '.motion_receipt'
```

Expect both invalid components to serialize as zero with `motion_valid=false`, a successful typed JSON round trip, and a clean window. Use the validity flag to interpret the numeric fields. A second control uses finite components with missing previous depth. Their recorded values are preserved and the motion remains unusable. The valid control and all six existing fault windows still pass.

### Catch stale but available motion

The pan moves the opaque panel 7.98 px between ticks 24 and 25. At pixel 1334 the current clean sample reprojects to the same panel in the previous frame. Setting only the candidate's X motion to zero points it at the previous wall. The candidate's current surface, depth and RGB still match the clean sample.

```sh
blood run prism.evidence_windows --release > windows.json
jq '{ok, checks, prior_id: .stale_motion.prior.id, control_id: .stale_motion.control.id, control_motion_x: .stale_motion.control.motion_x, actual_motion_x: .stale_motion.actual.motion_x, failed: .stale_motion.failed, surfaces: .stale_motion.surfaces}' windows.json
```

For the before run, export the SDK from [a33f10b](https://github.com/notakshayp/rakt/commit/a33f10bd41da99bc9e7af142cb5e179cbf57b398) and copy only the current `prism/evidence_windows.blood` into the export. The command writes the diagnostic and exits 1 because the stale motion passed the earlier comparison. The updated engine reports `ok=true`, `failed=true`, `motion=1` and `first_pixel=1334`. All 55 clean pairs retain 141,281 stable checks.

The diagnostic checks available motion for aligned samples with stable control history. Different vectors can still point to the same prior surface at the expected depth. Unavailable vectors keep their separate validity state. This offline CPU replay injects one motion value and leaves all presentation intervals null.

### Catch a wrong previous depth

In an exported SDK, run the [Prism regression](../examples/consumer/prism/previous_depth.blood) with Blood 0.0.19.

```sh
blood test --engine native -k 'rendered fence previous depth reaches the stable surface comparator' --show-output
```

The test draws the fence at tick 24 and draws the control and candidate independently at tick 25. At pixel 1334 it changes only the candidate's expected previous depth from the panel's 4 m to the wall's 12 m. Both X/Y motion components and the current color, surface and depth are identical.

For the before run, export [fe1d4c8](https://github.com/notakshayp/rakt/commit/fe1d4c834c3f2e61d82dfdda8924eaa20a966c35) and copy the new `prism/previous_depth.blood` into that SDK. The native check on Linux x86-64 used a scoped SDK containing the test, Prism's original fence renderer and the engine declarations used by the comparison.

| Revision | Stable samples | Motion faults | Native test |
| --- | ---: | ---: | --- |
| Before | 2,424 | 0 | Exit 1, `0 != 1` |
| With the previous-depth check | 2,424 | 1 at pixel 1334 | Exit 0 |

The clean pair still reports zero faults. The modified sample reports no current coverage, depth or light faults and fails the motion check because the previous image cannot satisfy its depth estimate. This test uses offline CPU frames and supplies no display timings.

## Measure CPU window inspection

Export the standalone SDK as above and run with Blood 0.0.19.

```sh
blood run prism.evidence_window_cost --release
blood run prism.evidence_windows --release > windows.json
```

The timing command pre-renders the same three 64 × 48 fence views at ticks 24 and 25. It reports the median of seven 1,000-window batches, excluding rendering, report serialization and file writes. For the control copy only the revised `prism/evidence_windows.blood` into the SDK exported from [555ff6e](https://github.com/notakshayp/rakt/commit/555ff6e95f24064094131f520579baa92fbcf4e4).

Three runs per build, interleaved on a shared Linux x86-64 host, gave batch medians of 349–429 ms before and 175–283 ms after. The median of those three was 400 ms before and 251 ms after. Each batch compared 2,424,000 stable pixels and the receipt digest matched. The original fence command and all seven existing files under `prism-results/replays` also matched byte for byte. The window now validates the three image buffers once, then reuses that validation when reading probes and comparing matched surfaces. This measures CPU inspection only. [Issue #67](https://github.com/notakshayp/rakt/issues/67)

## Timing and imagery from the same attempt

Use [the series verifier](../engine/route_series.blood) to compare a
route without keeping every full image. The [standalone game](../examples/consumer/prism/sequence_receipts.blood)
supplies a clean render and an independently rendered candidate at each
tick, together with clock and memory fixtures. Only the renderer and
verification work run here. Display, GPU and input times and the 64 MiB
RSS figure in this fixture are supplied values. Use the [M5 trial](sustained.md#isolated-hitches)
for device evidence.

In the separate consumer run the following with Blood 0.0.19.

```sh
blood run prism.sequence_receipts --release > receipt.json
cd prism-results/series
jq '{visual,verdict,failed,summary,pacing}' planted.json
jq '.series[148:150]' planted.json
jq '{from_frame,frame,flash,stable:.window.surfaces.checked}' incident-4.json
```

The shared **Temporal route and hitches** row reopens all five series
and the eight incident files. In the benchmark output the series names
have a `series-` prefix. The frame IDs start at one and ticks at zero.

| File | Attempts | Comparable pairs | Stable samples | Verdict |
| --- | ---: | ---: | ---: | --- |
| first | 56 | 55 | 139,728 | Pass |
| warm | 56 | 55 | 139,728 | Pass |
| sustained | 448 | 447 | 1,159,293 | Pass |
| planted | 448 | 446 | 1,156,481 | Fail |
| gaps | 56 | 52 | 132,808 | Missing |

The first two passes reach their first display at 64,000 and 2,000 µs.
For the three clean runs interval p50, p95, p99 and peak are all
16,667 µs with zero misses. In the planted run p99 is still 16,667 µs,
but frame 150 takes 100,000 µs. The sample-to-display delay reaches
101,002 µs on frame 207. Both old percentile targets still pass.
The new review reports one long interval and one slow input. It keeps
frames 149 and 150 with their raw observations. The gap run cuts at
frame 14 and loses presentation 24. Neither 24 nor 25 has an incoming
interval. Both retain a rendered probe.

Each incident is reloaded and reproduced twice from just the two ticks.
Replacing the candidate with a clean image must stop the reproduction.

| Ending frame | Fault | Evidence |
| ---: | --- | --- |
| 4 | Flash behind a moving rail | Pixel 2433, blue 0.750263 to 32. All 2,850 stable pixels are clean. |
| 26 | Stale motion | One reprojection misses its surface |
| 27 | Wrong mip | One stable probe takes another level |
| 28 | Held RGB | The clean pan changes while the candidate holds the prior image |
| 29 | Jitter | 0.25 px, with same-position comparisons unavailable |
| 30 | Flash on a stable surface | Red 16 at pixel 1334 |
| 31 | One-frame hole | One missing opaque sample |
| 32 | Depth jump | One doubled depth |

### Calling the verifier

1. Start with `rakt.temporal.start_series` and a complete set of
   `rakt.trials.Observation` rows, clock origin, optional measured RSS,
   pacing ceilings and image tolerances. The fixture allows 0.1 px
   drift, 1% depth error and 0.1 absolute linear colour error. The
   separate flash threshold is a positive excess above 4 over the
   current control at the same opaque surface and sample position.
   This catches a new reveal while allowing legitimately bright motion.
2. Give `record` the two views and the control probe index. It checks
   frame, tick, cut, skip, dimensions and any supplied interval before
   accepting either image. A rejected row can be corrected. Only the
   prior clean image carries forward. The series keeps the candidate
   inspection, including camera, ID, depth, projected size, tier,
   texture residency, sample choice and motion, next to its display
   interval and input delay. A skipped presentation can still have a
   rendered image. This interface requires that image and a named probe.
3. `finish_series` rejects a truncated route. A cut starts a new segment.
   An unaligned view or insufficient surface evidence leaves comparison
   missing. An observed failure takes priority over missing evidence.
   Look at both `visual` and `pacing.verdict` before the combined verdict.
   Clock-only review works independently through `rakt.trials.review`.
4. The limit is 65,536 attempts for images and 1,000,000 for clock-only
   review. All failures count. The first 32 incidents are retained.
   Two-frame windows include both probes, the current control and the
   comparison. Use `reproduce` with
   the game's own renders, the original frame numbers and the actual
   incoming intervals. The old pair and surface functions retain their
   existing evidence contract.

### Flashes without prior images

An aligned current control can expose an excess of light even on the first
display, a camera cut or the first display after a gap. The flash check
requires the same fully opaque surface, camera and sample position in
both images. A skipped presentation contributes no flash evidence.
The prior control is still required for motion and reprojection.

The same `prism.sequence_receipts` command writes a separate eight-attempt
`boundaries.json` and three `flash-FRAME.json` files. Frames 1, 3 and 5 each
contain a 32-unit blue excess at pixel zero. Frame 4 contains the same
defect but was skipped. Frame 6 is a bright cut with matching controls.
Only frames 1, 3 and 5 should fail.

For a single-frame incident, `from_frame` equals `frame`, `window` is null
and `flash` identifies the pixel, surface and both linear colours. Pass
the saved incident, clean and observed views and original tolerances to
`rakt.temporal.reproduce_flash`. The game replays each file twice and also
checks that the clean view alone cannot reproduce it. The shared suite
reopens all four files. These controls use supplied display times.
