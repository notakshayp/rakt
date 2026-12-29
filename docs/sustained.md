# A controlled presentation trial

This trial measures a foreground 720p Metal window running [Prism](../examples/consumer/prism/air_trial.blood) on a 16 GB M5 MacBook Air. Its small procedural island is a test of submission, presentation and telemetry. Use scene-specific trials for more expensive artwork. No device result follows from compiling the code.

## Run

Use Blood 0.0.19, a graphical session and one dedicated machine. Close other workloads and keep power, display settings and focus steady. Run only one timed scene on the machine. From a committed checkout, use `blood run rakt.bench -- --sustain` for automatic launch or `blood run rakt.bench -- --sustain-desktop` to open the signed Journey bundle when prompted. Allow at least six minutes. The launch deadline is 20 minutes. Escape cancels the game.

This mode exports a clean copy and runs only the profile. Normal CI exercises the analysis tests and marks device execution skipped. A mismatched machine rejects an explicit request. Before building Journey, the runner acquires an exclusive directory in the macOS user's system temporary directory. Both launch modes share it across checkouts. Coordinate other applications and accounts separately.

If the launch returns without a terminal Journey receipt, the check fails and keeps the shared lock. It publishes a failure row without copying the manifest or survey. This covers the launch deadline, a missing receipt and an `in_progress` receipt. A terminal Journey failure releases the lock. Confirm both Journey and the benchmark have exited before removing a stale lock. Run this cleanup in the same macOS account as the benchmark.

```sh
lock_dir=$(/usr/bin/getconf DARWIN_USER_TEMP_DIR) &&
  rmdir "${lock_dir:?}/rakt-sustained-presentation.lock"
```

Run `blood test --engine native --release -k 'sustained profile shares its lock between checkouts'` to verify contention without opening a window. The test creates two separate working directories, acquires from the first, rejects an acquisition from the second, then releases and retries successfully. On macOS it also resolves the actual lock location from both directories and checks that it is the same. The former checkout-relative lock allowed both attempts. [Issue #76](https://github.com/notakshayp/rakt/issues/76)

Run `blood test --engine native --release --show-output -k 'sustained profile retains its lock without terminal receipt'` to exercise the production result handler with test receipts and actual lock operations. On an unknown result, expect `acquired=true competing=false manifest=false survey=false`. A terminal failure then releases the lock and prints `terminal_failure_retry=true`. The previous completion path admitted the competing checkout and published the partial files. Foreground timing still requires the M5 trial.

## Protocol

Each lap advances a horizontal collision ray through a crystal collider and moves a camera once around its island in 600 fixed ticks. The game samples the input clock before simulation, submits a full-detail 1280 × 720 drawable and later retires the corresponding command and display receipt. A schedules synchronously. B allows two frames in flight. Attempts are paced at 60 Hz. No readback or JSON serialization occurs inside a timed pass.

| Order | Attempt count | State | Mode |
| --- | ---: | --- | --- |
| 0 | 600 | First run of the process | A |
| 1–2 | 600 each | Warmed pipeline and mesh | A then B |
| 3–4 | 600 each | Reversed order | B then A |
| 5 | 18,001 | Continuous traversal over 30 laps | B |

The profile reveals the Metal layer before the first drawable. It waits up to 120 seconds for keyboard focus and three consecutive exposed-window updates sampled at 50 ms. This adds at least 100 ms to the cold delay, which is included in full. No trial frame is drawn during setup or discarded during collection. A command may finish before its drawable has a display timestamp. When retiring the oldest of two outstanding frames, the sampler waits up to 100 ms for Metal to stamp it. This wait can limit throughput. Missing values stay missing. The sampler saves the raw observations when it cannot compute intervals. For the image comparison only, the app rebuilds the Metal layer with texture copies enabled.

The first delay starts at entry to the Blood game and includes setup and pipeline creation. It excludes launch services and the loader. OS and driver caches remain untouched. Later first delays start just before scheduling a pass. Passes share the pipeline, mesh, window and renderer. There is a gap for retirement and reporting between passes. The final pass must span at least 299 seconds of display timestamps.

The first lap's collision sequence must include hits and misses, agree across trials and repeat on subsequent laps. After timing, twelve matched poses require identical 720p decoded content by exact PNG comparison across offscreen capture, synchronous drawable and queued drawable copies. Image readback and the separate offline production route carry no live FPS claim.

## Evidence

The [suite](../bench/survey_device.blood) writes a revision-specific `manifest.json`, the six summary records in `report.json` and the `survey` directory. Each `pass-N.json` contains the trial clock origin `begin_us` and three parallel arrays. The verifier requires consecutive frames starting at one and the exact zero-based route tick at each array index. After copying the evidence, it verifies the BLAKE3 digest of each complete pass file against its recorded `pass_digest` before recalculating the timing summary and display series. The app records this digest after the timed pass, covering the landmark projection and motion fields as well as timing and collision. It checks one collision value per attempt, recalculates the first lap's hit count and fingerprint, and checks that each later lap repeats the first. A missing file, a missing counter or a disagreement with the saved attempts disqualifies the profile. The archived raw pass also records its order, queue mode and cache state inside the digest. All three must agree with its summary. The live runner generates both records together. Older raw files remain readable for diagnosis. The verifier also requires the cache state and an explicit scheduling flag on every pass. The state is `first_process` for pass 0, `warm` for passes 1–4 and `sustained` for pass 5. Passes 2, 3 and 5 must report `queued: true`. The synchronous passes must report `queued: false`.

Run `blood test --engine native --release --show-output -k 'sustained profile requires recorded cache and scheduling modes'` for the portable protocol check. The test constructs all six summaries from the trial analyzer. The intact report passes. Changing the first-process state to warm, omitting the sustained cache state, and omitting or nulling the synchronous scheduling flag each fail. The previous verifier accepted all four changes. This check uses supplied timing observations. [Issue #76](https://github.com/notakshayp/rakt/issues/76)

For each matched triplet, the app saves `pose-0.png` through `pose-11.png` and reports their BLAKE3 digests in `pose_pngs`, in order. The suite reopens those regular files from the copied `survey` directory, caps each read at 4 MiB, and checks each digest. A missing, linked or changed file disqualifies the profile even when the app reported parity. The app records the digests after the timed runs. [Issue #76](https://github.com/notakshayp/rakt/issues/76)

- **observations** includes acquisition, submission, completion wait, input, focus, presentation and GPU duration. Submission is host time inside the draw call. It may include acquisition and completion. Never add overlapping counters.
- **display** includes actual intervals, sample-to-display delay, gaps and cuts. The first frame of each trial begins a new segment. A missing timestamp breaks both adjacent intervals. Input delay starts at the simulated input sample and excludes human and physical display response.
- **landmarks** tracks the crystal by its authored ID, submitted camera, projected diameter, axial depth, tier and unjittered motion in pixels, positive Y up. These are world projections, independent of visibility and the fragment buffer. The crystal uses procedural materials at a fixed tier, so its texture residency is null. The [fence control](benchmarks.md#check-stable-surfaces) exercises actual atlas decisions and stable-surface diagnostics separately.

Run `blood test -k 'sustained gameplay matches' -k 'sustained profile' --engine native --release` to check the saved collision and timing evidence without a desktop. The tests use the Prism crystal and collision ray. They verify a complete first lap, then remove recorded collision data, change the hit count or fingerprint, and flip a hit in the next lap. With an artificial display clock, the authored 601-attempt sequence passes. Relabeling every tick by one lap or skipping tick 600 fails even when collision flags, intervals and the recalculated display series agree with the rest of the record. The `sustained profile ties` test checks the timing summary separately.

Run `blood test --engine native --release -k 'requires archived passes and parity PNGs'` to check the storage gate with six constructed timing files and twelve existing 720p engine captures. It accepts the complete archive, then removes `pose-11.png`, links it to the original, shortens it by one byte and substitutes another capture. The parity digest check rejects all four modifications. The same test changes one archived landmark depth from 17.5 to 18.5 with timing and collision fixed, then removes the pass digests as a separate control. The earlier gate accepted both controls. The current gate refuses both and accepts the intact archive. This exercise verifies archive retention. The test also swaps the synchronous pass 1 and queued pass 2 along with their recorded digests. The previous check accepted this pair, while the new check refuses the archive even when the hashes and timing summaries agree. The intact archive still passes. Foreground M5 timing and live triplet parity require the full device trial.

[`rakt.trials.analyze`](../engine/trials.blood) reports p50, p95, p99 and worst intervals, missed 30 and 60 Hz deadlines, worst frame, peak process RSS, GPU and input ranges. RSS is a process high-water mark, so later passes may include allocations from earlier reporting. Unavailable timestamps, GPU counts and memory stay missing. A false focus sample or missing required counter disqualifies the phase. A cut inside the measured phase ends the preceding interval. The report keeps the remaining samples for diagnosis and disqualifies the phase if fewer than one interval per adjacent frame pair remains. The first frame may start a segment. A changed or unknown power source at the two endpoints disqualifies the run. The manifest records the optional thermal status text reported by macOS at the endpoints. These endpoint samples cannot exclude a mid-run power or thermal transition.

Presentation timestamps are quantized to whole microseconds. The trial and the report verifier use the same upper limit of 33,334 µs for the 30 Hz baseline and 16,667 µs for the 60 Hz stretch. Report each outcome separately across both warm B passes and the sustained B pass. A is the paired control. Compare 1 against 2 and 4 against 3 separately to spot order effects. Preserve misses even if a percentile passes. Inspect the worst frame with adjacent attempts in its pass file. Unavailable hardware, skipped tests or a missing independent comparison cannot establish either budget.

Run `blood test --engine native --release --show-output -k 'sustained profile checks rounded presentation deadlines consistently'` for the portable receipt check. It sends six complete pass summaries from the trial analyzer to the report verifier for each supplied cadence. At 16,667 µs both budgets pass. At 33,334 µs only the baseline passes. The previous verifier rejected both of those correct summaries. A cadence 1 µs above either limit fails the corresponding budget, and its truthful report is accepted as evidence. Both budget flags must be explicit booleans. A missing, null or incorrect flag is rejected even when the budget fails. [Issue #76](https://github.com/notakshayp/rakt/issues/76)


### Retiring display receipts

Orbit and the four-view trial use the same 100 ms upper bound as the Air profile when waiting for a display timestamp. The previous two-slot path could retire a completed GPU command before the compositor had stamped its drawable. In the combined desktop test the first four-view mode had only 386 of 900 stamps. Orbit had 897, 832, 579 and 826, despite having all 900 GPU durations in every mode. The run failed the original coverage gates.

The bounded wait occurs before retirement. It can delay subsequent submissions. Missing timestamps remain unavailable after the deadline, including on a covered or inactive desktop. The existing 90% four-view and 95% Orbit coverage gates still apply. Image comparisons continue to use immediate collection after the GPU has finished copying.
