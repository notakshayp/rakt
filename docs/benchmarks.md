# Benchmarks and checks

[Mac results](evidence/benchmarks.md) · [Machine-readable results](evidence/benchmarks.json) · [Nightly runs](https://github.com/notakshayp/rakt/actions/workflows/nightly.yml) · [Play Alpine Pass](#play-the-standalone-example)

## Which run should I check?

| Goal | Where to look or what to run |
| --- | --- |
| Review a pull request | Check that the quick **Blood** workflow passes on Linux. macOS runs after the merge. Then read the full suite and speed results that the author posted for the revision. |
| Check main or a release | Open the [**Nightly** workflow](#when-each-suite-runs) and read the Linux and macOS job summaries. Each one lists passes, failures and skips. Check the packaging step separately. |
| Check a commit locally | Run `blood run rakt.bench` from the repository root. This is the same portable suite as the nightly run. |
| Compare visuals, GPU cost or pacing | Run `blood run rakt.bench -- --metal` in an Apple Silicon Mac desktop session. It includes the portable suite. |
| Check the [Windows release](windows.md) | Run `blood run rakt.bench -- --windows` on an x64 Windows desktop. This includes the portable suite, the root command and its windows, Last Light, Win32, audio and Direct3D 12. |
| Repeat Depot startup | Run `blood run rakt.bench -- --depot` on an Apple Silicon desktop for [20 alternating launches](bundles.md#repeating-the-depot-startup-trial) and the release checks alone. The repeated Mac measurements are pending. |
| Inspect a single item | Open the [JSON report](evidence/benchmarks.json) and find its name in `checks`. Follow the guides below for individual debugging commands. |

Use Git and [Blood 0.0.19](https://github.com/anomalyco/blood/releases/tag/v0.0.19) on Linux x86-64, macOS arm64 or [Windows x64](windows.md). Keep the compiler's support files beside it and put its directory on `PATH`. On macOS install the command line developer tools. Only one checkout is needed. The [runner](../bench/checks.blood) exports the current commit into a fresh directory under `out/benchmarks` or `out/b` on Windows. It never looks up other contributors' worktrees. Run from a clean checkout so the runner itself matches the commit. Uncommitted game and engine edits are excluded.

The latest report is `out/benchmarks/report.md` with data in `out/benchmarks/report.json`. Use the printed `out/benchmarks/<commit>-<run>/` or Windows `out/b/<short-commit>-<run>/` directory to compare two runs. It retains both reports, the Mac app when built, and the Alpine image pairs after a hardware run. Successful runs discard their temporary source and build tree. Failed runs retain it for debugging. The runner returns 0 on success, 1 for failed checks, 2 for usage or setup errors and 3 for file or report errors.

### Windows desktop

Start in [a configured PowerShell session](windows.md). Use a short checkout such as `C:\src\rakt`. The runner reserves space for nested builds by checking that the absolute path through `out/b/<short-commit>-<run>/src` fits in 70 UTF-16 code units. It keeps the full commit ID in each report. The Windows desktop profile records `windows_requested` in the JSON report.

```powershell
blood run rakt.bench -- --windows
Get-Content out\benchmarks\report.md
```

Run one desktop benchmark at a time. Keep the desktop unlocked and the test window visible. The runner builds the [release](../bench/windows_release.blood) from the exported commit and keeps the Windows files in the printed run folder under `windows`. Use the checks of the [root command](../bench/windows_root.blood) and of the [release](../bench/windows.blood) to distinguish a failed build from an unavailable device.

| Check | What to look for |
| --- | --- |
| Windows headless | Build `rakt.headless` separately and run `policy`. This check runs on Windows even without `--windows`. **Build and policy** uses `rakt.main` on Windows. |
| Rakt doctor, Rakt D3D12 probe | Run `doctor --json` and `d3d12 --json`. Require every field, three triangles read back exactly, no device reference left and the kind of adapter that doctor named. A software adapter is named as such. A computer without any adapter skips the probe, and only if doctor found none as well. |
| Rakt refusals | Send nine invalid requests covering commands, game names, options, missing or damaged recordings and visible MCP without a project. Each must give its own exit code and reason and nothing else. |
| Rakt play, one row each for ember, gate, broken, bell and silent, and Rakt watch | Run `play NAME --smoke` and `watch fixtures/ember.rkt --smoke`. Require exit 0, exactly 60 presented pictures, both window sizes and a game clock in range. Ember has to wait on its title at tick 0. A window or sound device that is not given back fails the row. |
| Rakt visible MCP | Play Gate through open pipes, one request at a time, first without a window and then with `--visible`. Require a visible, restored window belonging to the child with its live caption after a successful presentation, seven matching JSON-RPC replies to the [fixed requests](../fixtures/visible.jsonl), the expected revisions and ticks, and the exact 320 × 180 [recorded picture](evidence/gate-40.png) at tick 40. The program must wait for more requests with its input open and exit 0 within five seconds after it closes. |
| Windows packages | Check and test the staged SDK, platform packages, game and cooker. |
| Last Light release, replay and Headland CPU reference | Unpack and verify the seven files, refuse damaged shaders, compare the six checkpoints of the 480-tick route byte for byte and check scene selection and clipping without a GPU. |
| Win32 input and resize, Windows PCM | Exercise window events and resizing, drain a muted stereo stream and check cleanup. A missing audio device and untested physical controller input appear as skips. |
| D3D12 adapters, clears and copies, scene and compute | Inspect results for each usable hardware adapter, including readbacks, indirect draws and compute. Software adapters and an unavailable debug layer have separate skip rows. |
| Last Light window and device loss | Resize and restore the window and verify that removing the device and rebuilding resources preserves the simulation. |
| Last Light demo | Let the unpacked player finish the muted rescue. Require 480 ticks, rescue at tick 390, 480 draws, 480 presentations and a clean shutdown. Closing early fails this check. |
| Last Light D3D12 capture, pictures and timing | Check six [reference images](windows.md#check-the-rescue), report per-frame timing and memory, and inspect the measured percentiles and misses. |

The MCP check gives each session 60 seconds and each reply ten seconds from the start of its request. A partial line does not restart the clock. The runner rejects output already waiting before the next request. After the last reply it checks that the process and its response pipe stay open for 200 ms. It then closes the input and reads both streams through EOF. Each reply, all trailing output and all diagnostics have separate 1 MiB limits. The operating system and the process library can buffer additional data between reads.

The root rows use the `rakt.exe` from **Build and policy** and are skipped without it. They run before the release, so a broken release does not hide them. To repeat one, build the [root command](windows.md#the-root-command) and run it with the same arguments.

```powershell
.\rakt.exe doctor --json
.\rakt.exe d3d12 --json
.\rakt.exe play gate --smoke
.\rakt.exe watch fixtures\ember.rkt --smoke
```

A smoke run ends by itself after a line such as `Presented 60 frames, tick 49, focus true` on standard error. It exits 4 with a reason if the window missed a size, refused a picture, closed early or was not given back. The tick depends on speed. These rows measure no frame rate, compare no pixels on the screen and play silence. The MCP row compares the picture in the reply. It uses pipes only. Input redirected from a file, and a person who takes over with **T**, need a separate check. On other systems or without `--windows`, the 24 desktop checks appear as skips.

### Reproduce a compiler process failure

The Engine and SDK rows record the failed phase (`check` or `test`) and the observed process result. The report uses an exit code for a normal exit and a signal number for signal termination. Deadlines and process I/O errors get their own kinds. Command arguments, paths and child output stay in the local console instead of the report.

On Linux or macOS with Blood 0.0.19, build the row probe once and use a fixture compiler that runs without printing anything. The signal case stops only the fixture process.

```sh
mkdir -p out
blood build rakt.checks.benchmark_process_probe --release -o out/benchmark-process-probe
fixture=$(mktemp -d out/bench-command.XXXXXX)
cat > "$fixture/blood" <<'SH'
#!/bin/sh
case "$1:${RAKT_CHECK_PROBE:-}" in
    check:check-exit) exit 7 ;;
    check:*) exit 0 ;;
    test:signal) kill -KILL "$$" ;;
    test:exit) exit 137 ;;
    test:*) exit 0 ;;
    *) exit 2 ;;
esac
SH
chmod +x "$fixture/blood"
for mode in ok check-exit exit signal; do
    PATH="$PWD/$fixture:$PATH" RAKT_CHECK_PROBE="$mode" ./out/benchmark-process-probe
done
```

Copy only `bench/command_probe.blood` to [f850faa](https://github.com/notakshayp/rakt/commit/f850faa94afe6d95674f062e87113f22441c0320) and repeat the commands for the baseline. Both versions pass the `ok` control and refuse the three failures.

| Fixture | Previous report data | Current report data |
| --- | --- | --- |
| Check exits 7 | `null` | `phase: check, kind: exit, exit_code: 7` |
| Test exits 137 | `null` | `phase: test, kind: exit, exit_code: 137` |
| Test receives SIGKILL | `null` | `phase: test, kind: signal, signal: 9` |

The native `benchmark command reports a deadline` test also checks that an expired deadline is recorded as `timeout`. A signal number by itself gives no cause for the termination.

Hardware checks are **skipped** in portable mode. An explicit Metal request fails if Metal is unavailable. In a restricted terminal that cannot launch apps, use `blood run rakt.bench -- --desktop` and open each local bundle as its path appears. This runs the same measurements and waits up to five minutes per launch. Keep the machine awake, do one hardware run at a time and avoid competing workloads. The normal `--metal` path opens and closes the apps automatically.

## When each suite runs

| When | What runs |
| --- | --- |
| Every push to a pull request that changes more than Markdown | `blood check`, `blood test`, the build, the policy check and `blood check` on the separate packages, on Linux |
| Every merge to main that changes more than Markdown | The same checks on macOS. A newer merge replaces an older run |
| Twice a day on main, if it changed since the last pass | The full suite on both, `rakt.compare` on Linux and the packages for both. If everything passes, a [release](#releases) |
| Every push to a `release/` branch | Both full suites, the Linux comparison and the packages |
| Every push to a `release/verify-` branch | The same, on Linux only |
| Every `v` tag | Link to a verified release run on the same commit, or run the full matrix. Then a [release](#releases) |

### Split the suite

Nightly splits the suite over six Linux and three macOS machines. Each machine runs `--part`, and a last job joins the reports. Every group of checks belongs to exactly one part. The join refuses a missing part or one from another commit, platform or split, then checks the [reviewed counters](../bench/baselines.json) that span parts. To do the same by hand, use one clean checkout per part.

```sh
blood run rakt.bench -- --part 1/3   # also 2/3 and 3/3, on any machine of the same kind
# collect each out/benchmarks/part-K.json in one checkout, then
blood run rakt.bench -- --join 3
```

Only portable runs can be split. Run `--windows` or `--metal` separately. Part 1 records the skipped desktop checks. The join checks the baselines once, including when you use `--part 1/1` followed by `--join 1`.

GitHub runs only a few macOS jobs at a time for the whole repository. A full Mac suite on every `release/verify-` branch kept pull requests waiting for up to an hour, so those branches use Linux. When a change needs the full Mac suite, start **Nightly** by hand on its branch.

### Releases

Each passing run on main publishes a pre-release named `nightly-<date>-<commit>`. Each `v` tag publishes its own. Both carry the Mac apps, the Linux command line with the Buoy sample, the SDK and checksums. If a release for the tag already exists, the workflow adds only missing files and leaves its text alone. The Mac apps have a local signature and are not notarized.

Pull requests don't run the full suite in CI. Authors run `blood run rakt.bench` and `blood run rakt.compare -- HEAD^1` on the committed revision, on Linux, macOS or Windows, and post the results. Before a release, push its commit to a `release/` branch and tag it only after both platforms pass. To run the full suite on any other branch, start **Nightly** by hand from the Actions page.

### Verify a version tag

Open the tag's **plan** summary. A reused result links to the original Nightly run.
The most recent release push for this exact commit must have started within
24 hours, after the last successful main run. Both platforms must have joined
all their parts. The **speed** comparison must have passed and **package
macos-arm64** must have packaged the apps and built the separate Metal consumer. A successful retry can supply the missing platform.
Incomplete job lists, missing steps and failed release lookups all trigger a
fresh matrix. Manual runs always request fresh checks.

To try the decision without pushing a tag, use a trusted checkout with Bash,
jq and an authenticated GitHub CLI. Supply a release branch commit as `REV`.
This only reads Actions metadata. It never downloads or executes a build.

```sh
(
  set -eo pipefail
  d=$(mktemp -d)
  export GITHUB_REPOSITORY=notakshayp/rakt GITHUB_SERVER_URL=https://github.com
  export GITHUB_EVENT_NAME=push GITHUB_REF=refs/tags/v-example
  export GITHUB_SHA=${REV:?set REV to the full release commit}
  export GITHUB_OUTPUT="$d/output" GITHUB_STEP_SUMMARY="$d/summary"
  sed -n '/^          runs=/,/^          echo "run=/p' .github/workflows/nightly.yml |
    bash -eo pipefail
  cat "$d/output" "$d/summary"
)
```

`run=false` with a link means the tag would reuse the proof. Try a commit
without a release run to see `run=true`. The same commit becomes ineligible
as the main comparison changes or the proof expires.

If a nightly job fails on main, the workflow opens an issue or adds to the open one. Fix that before merging other work.

GitHub cancels a macOS job when no runner is free, with the message "The job was not acquired by Runner". That job did not run, so it is neither a pass nor a failure of the code. [Retry missing runners](../.github/workflows/retry.yml) starts it again, up to three times. After that, run it again by hand. The next nightly run also repeats a revision that did not pass on both platforms.

## What the report measures

| Check | Evidence and pass criteria |
| --- | --- |
| [Extension lifecycle](extensions.md) | Load an independent Blood component, reject incompatible and failed upgrades, verify the previous behavior, replace its revision and account for all four cleanups after shutdown. |
| [Standalone release](standalone.md) | Generate and release Buoy twice from a pinned SDK. Compare replay and asset fingerprints, require SDK and resource drift rejection, and report bytes, startup time and target probes. Use `--metal` for signed Apple Silicon launch. |
| [Prism preflight](metal-consumer.md#check-assets-before-opening-metal) | Accept one masked asset and check seven ordered diagnostics across three other assets in the isolated SDK, without a GPU. |
| [Watersheds](watersheds.md) | Compare two terrain recipes in forward, reverse and shuffled tile order. Validate drainage, catchments, normals, contacts, baked tiles and image pairs. Record generation and request times in ns and process peak RSS in bytes. |
| [Runoff and tracks](runoff.md) | Compare all 180 weather ticks at 30 and 60 Hz. Verify shelter, ice, track persistence at two detail levels, material response, flood crossings, stream rise, exact mass and CPU step time. |
| [Texture atlas](mips.md) | Check 48,600 samples against an independent wrap reference and catch 144 leaks in the control. With Metal, require 96 matching diagnostic images, including coarse fallback with a zero-byte transfer budget. |
| [Mip residency and traversal](mips.md#traversal-and-transfer-measurements) | Verify predictive loading and a zero-transfer teleport. On Metal, check 2,304,000 oblique, warped and mirrored samples across two sizes, preserve the previous binding during eight asynchronous uploads and require exact agreement after promotion. Record bytes, timings, peak rate and transition error. |
| [Distant cells](distant-cells.md) | Regenerate 32,784 entities after restart, verify four durable deltas and compare 33 near and distant color, ID and depth frames. Report projection jitter, slot growth and process peak RSS. |
| [Save recovery](saves.md) | Verify cancellation, a restart between stage and publication, corruption fallback and a v1 migration. Compare four events, v1 and v2 bytes and synchronous wall times in ns. |
| [The Last Crossing](last-crossing.md) | Compare five story states across two modeled detail levels with and without a service-room reload. Check the door, light, key, signal and captions. No timing or rendering. |
| [The service room](service-room.md) | Draw the room at the 300-second save and after the repair at 480 seconds on the CPU. From brightness alone, find breaker three in the first picture and none in the second, also in three simulated kinds of color blindness. Refuse a blank picture and one with two odd breakers as a repair. Follow the fault to all five breakers, miss a fault that only changes color, see the tube, board and pier lamp brighten, load the save, start and hear the new music on the next bar and refuse 12 wrong inputs. The time for a picture is reported only. |
| [Prism visibility](visibility.md) | Compare the camera, two reflected views and a light using the same five boxes in the standalone SDK. The report includes each ordered ID list. |
| [Spillway and immersion](spillway.md) | Trace a marker through five reaches and two lake levels, count immersion and shoreline events, verify mirror IDs, and time CPU samples and 55 cross sections. |
| [Headless bank survey](survey.md) | Compare 4,608 seeded poses with a clean generator. Require seven distinct findings, exact four-input replays twice each and a passing reflection probe from a separate process. Report elapsed ns. |
| [Bank rule replacement](survey.md) | Compare two asset sets at the same Bank pose. Clearing rule 701 and introducing rule 702 must both appear in the change report. Replay rule 702 twice with the exact four-input suffix. |
| [Mesh pages](mesh-pages.md) | Fly 128 matched software-rendered frames from the valley to two scanned boulders. Check coverage through delayed reads and teleports. Record resident payloads, process RSS, per-asset evictions, CPU page service stalls, silhouette distance, depth error and p95. |
| [Resident chunks](visibility.md#resident-chunks) | Rebuild 270 moving view lists with zero geometry uploads and replace 528 bytes. On Metal, match 40 pairs of ID and depth images against full draws. The camera-only control must lose content in both reflections and the light. |
| [Render graph](render-graph.md) | Compile capability profiles and run three ordered draws through split and fused CPU schedules. Check linear RGB within one code value per channel, timestamps, traffic and live storage. With `--metal`, require an Apple GPU memoryless depth texture and device timestamps. |
| [Raster shader languages](graph-capture.md) | Generate the same projection and color stages for Metal, GLSL and HLSL. Require all five source files, then compile the Metal library on Mac or four stages with glslang elsewhere. Report missing compilers. |
| [Draw and compute](render-list.md) | Compile the same indexed and compute stages for each target. Compare five scenes over 95 submissions and check 38,304,000 RGB pixels exactly. Report full and retained p50 and p95 at two extents, an unavailable-feature fallback, CPU and device times and allocation counts. Detect all five single-code changes. Simulate split and retained D3D12 submissions. On Vulkan require an exact retry after simulated fence and idle wait failures. |
| [Indexed graph on Vulkan](graph-capture.md) | Draw the same three indexed layers in split and fused groups on the CPU and a validated Vulkan device. At five camera positions in two sizes compare 4,896,000 pixels per pair, including edges, with zero RGB differences. Altering one color code must change exactly 1,296 pixels. Verify the saved PNGs against frame 144. Check group counts, buffer and index sizes and both diagnostic streams. Report software and physical devices separately. |
| [Four-view presentation](visibility.md#four-view-presentation) | Check 96 ID and depth pairs and three 900-frame Metal runs at 720p. Require two 528-byte replacements, matching independent draws and measured display intervals. |
| [Gate crash window](crash-window.md) | Keep the newest 120 inputs after 3,601 ticks and replay from checkpoint 3,481 in a separate process. Verify position and the gate event, reject a truncated file and check that a failed destination leaves the capture readable. |
| [Gate crash recovery](crash-window.md#preserve-a-checkpoint-across-an-interrupted-write) | Publish a Gate window, then exit a separate writer before publication. Replay the committed generation after the writer exits and after a refused publication. Verify that the next publication reuses its staged file. Truncate and then extend the newest generation beyond 1 MiB, verify fallback by replay, republish the damaged side and reject a directory at the slot path. |
| [Gate timeout capture](crash-window.md#capture-a-gate-goal-timeout) | Miss the open-gate goal after 140 idle ticks. Opt-in capture preserves exit 1 and the diagnostic, replays 120 inputs from checkpoint 20 in a new process, and reports a refused crash-store write separately. Obstruct the optional tape path and require exit 3 with the same recoverable timeout. A 29-tick timeout replays from spawn. The stock disconnected-plate route replays 40 inputs with the gate still closed. Successful opted-in recordings match the stock tape byte for byte. A successful game with an obstructed tape and a malformed fixture both leave the crash store empty. |
| [Gate trap capture](crash-window.md#capture-a-gate-runtime-trap) | Launch from a path containing a space and an equals sign. Stop the separate Blood worker before input 141. Preserve native trap, abort, arithmetic, bus, illegal-instruction and segmentation signal exits, plus exit 3 for watchdog expiry. Require signal 4 and ordinary exit 132 to remain distinct after reading the same 140 inputs through the scenario supervisor's bounded pipe. Replay 120 inputs through tick 140 in a fresh process. Keep the trap status on a refused write. Ordinary exits matching the arithmetic, bus or illegal-instruction supervisor exit codes and termination leave no capture. |
| [Mossfall](mossfall.md) | Replay 1,080 ticks twice and compare the packed geometry digest and seven debug views at six poses. Check typed material slots, stream and gravel roughness, and foliage coverage at each mip. Archive 49 complete 320×180 CPU PNGs with matching planned and unculled color at each pose and distinct decoded color at each of the six ticks. Check that 2,158 vertex-only updates retain identical index data, skip index generation and charge only the new vertices in CPU submission accounting. Require zero new heap allocations in 3,238 warmed mesh preparations and 1,079 warmed draw plans. On Metal, check the same gameplay digest, visibility, interaction and 1,049 post-warmup display intervals. The portable display control injects a hitch and a missing timestamp. |
| [Scene plan and Prism scene](metal-consumer.md#render-a-scene-with-shadows-and-a-reflection) | Verify per-view selection and reject a budget one byte too small. On Metal, require nine byte-exact comparisons, three live presentations and unchanged geometry uploads across a resize. Record CPU encoding in ns and whole-command GPU duration in µs when available. |
| [Pose budgets](pose-budget.md) | Compare four clip encodings, the 1, 32 and 256 rig stair runs at three rates and an isolated vertex skinning probe with `--metal`. |
| [Scene atmosphere](metal-consumer.md#use-the-public-api) | Verify the 64-byte lens extension and the disabled record. Freeze noon and midnight at the same location and check the +Y and +Z reference colors. Compile the live resolve on macOS when the Metal compiler is installed. |
| [Lantern Market](scene-lighting.md) | Compare 1, 32 and 256 lights at nine poses against all lamps. Check 80,000 near-range samples across a 524,288 m translation, cascade seams, shimmer, tile reuse, storage and timing. Separate software Vulkan, physical Vulkan and live Metal results. |
| [Tarn atmosphere](atmosphere.md) | Compare dawn through night, shelter, fog range, wind, solar shadow, reflected sky, history rejection and packed volume layers. Add matched Metal draws with `--metal`. |
| [Quay lighting](quay-lighting.md) | Compare nine software targets against full geometry, measure nearby lamp response and ridge isolation, move a blocker, track a post in two mirrors and report pass timings and live target bytes. |
| [Room lighting](indirect.md) | Compare 4 and 64 samples against 1,024 across a thin wall. Check emissive panel moves, a geometry edit and cave teleport. On Metal compare six device results with the CPU at the same budgets. |
| [Mossfall waterfall](mossfall-waterfall.md) | Check all 16,200 animated panel seams, a foot below the stream surface and stable index bytes over the 1,080-tick route. |
| [Cloth and articulation](flex.md) | Repeat a partial-body impact, recover a free root and pull a cape through a doorway. Compare solver budgets, contact, angular limits, pinning, stretch and clipping. |
| [Courier animation](motion.md) | Compare a data-driven route with the original player at all 216 samples across three update rates. Match 72 solved poses and both 1280 × 720 frames at the jump. Recount the changed pixels when only the sprint rule waits one more tick. At 1, 32 and 256 rigs, verify five state changes, eleven markers, a physics landing, hand contact and sub-millimetre placement limits across a turn, uphill sprint, jump and reach. Record CPU cost in ns. |
| [Action map and UI](inputs.md) | Run the Harbour Lights puzzle through four synthetic device routes and headless actions. Verify releases, focus, 200% German text, explicit line hit targets, feedback requests and CPU frame time. |
| [Scene workshop](workshop.md) | Build from blank, inspect and edit a prefab, undo and redo, reject stale edits and reopen 24 frames in a second process. Compare entity states and plan images and record edit time. |
| [World inspector](world-inspector.md) | Trace an offscreen object to a prefab, change its transform, reload a checkpoint and repeat. Verify two pairs of images, cell, material, body, motion, per-view pixels, edit time and input release. |
| [Scene entities](entities.md) | Replay Switchyard with two prefabs, a moving character, a linked switch, camera follow and a level transition. Compare nine active and six blocked snapshots including event order, entity counts and replay time. |
| [Entity columns](entity-columns.md) | Update 100,000 moving objects and a typed light field on 1, 2, 4 and 8 requested workers. Check 13.2 million rows per width, reject one wrong child and match the expected trace digest using both a closed-form reference and each pool. Require no steady allocations or managed buffer copies. Allow 64 MiB of reserved table and field buffers. Record motion and combined p95 in ns. |
| [Dense entity hierarchy](entity-columns.md#check-a-dense-hierarchy) | Advance 100,000 active rows with 99,999 links over 17 levels. Compare 132 ticks per pool with an independent root-to-leaf trace. Check two subsequent root turns, cell regrouping, 200,000 changes and zero steady allocations and copies. Include the pose buffer in the 64 MiB ceiling. |
| [Peer replay](netplay.md) | Drive two prediction clients for 200 headless ticks with variable delay, loss, a late join and a reconnect. Check packet caps, immediate input, interest, corrections and exact convergence to local replay. |
| [Quay](metal-consumer.md#queue-a-multipass-scene) | Check asset IDs, map requirements and isolated shadow and mirror selections. Verify the CPU material map identifies the typed water and both panel slots. Recheck eight recorded Metal triplets and four saved controls offline. On Metal, compare fresh blocking and queued drawable pairs to unculled captures with two target sizes. Verify five material controls, queue limits, replacement, resize and shutdown. |
| [Prism display queue](metal-consumer.md#measure-the-live-frame-queue) | Four matched 30-second runs at 720p with Metal. Check presentation and input timing, queue depth, replacement counts, 24 image triplets and shutdown. |
| [M5 sustained presentation](sustained.md) | Use `--sustain` or `--sustain-desktop` alone for one first-process pass, two reversed 720p pairs and a five-minute queued traversal. Require power, focus, display and GPU evidence, matching collision routes and 12 matching image triplets. Match the archived PNG digests and recompute each summary from the recorded attempts and peak process RSS. |
| [M5 presentation hitches](sustained.md#isolated-hitches) | After archive verification, save six clock and camera windows. Every queued interval must stay within 66,668 µs and sample-to-display within 100,000 µs in addition to meeting the 30 Hz target. |
| [M5 foreground image sequence](display-sequence.md#check-every-presented-image-on-metal) | Run `--sustain-images` or `--sustain-images-desktop` alone. Compare 21,001 Metal drawable copies with 600 independent references. **M5 image sequence hitches** includes readback costs and has its own result. |
| [Ridge occlusion](visibility.md#occlusion-after-the-opaque-pass) | Match full depth, IDs and color for 24 CPU poses. Record selection and draw totals in ns for 12 blocked and 12 open views. With Metal, compare all 48 pairs of ID and depth images and time the ID draws in µs. |
| [Tunnel restart](tunnels.md) | Carve, fill and reopen a tile seam. Require ten exact image pairs, bidirectional collision checks, nine invalidated queries, a clean restart and update times. |
| [Crowd navigation](navigation.md) | Close a market door, unload a crossing and move the goal. Check both visibility runs for identical events, 24 arrivals, bounded searches, waiting and CPU time. |
| [Masked ridge views and inspection](visibility.md#masked-ridge-views) | Match all 72 camera, mirror and light views, retain every stale query and explain one tree across a cut. With Metal, compare 144 pairs of ID and depth images and record 24 live full and selected draws through completion, including selection and index updates. |
| [Bounded tile preparation](jobs.md) | Compare one and three native workers. Test late scene and buffer retirement, cancellation, dependencies and failure, then verify staging lifetimes and record owner wait in ns. |
| [Ridge geometry and hardware](world-project.md#run-ridge-on-an-apple-m5) | Match all 96 indexed submissions to the terrain stream. On Apple M5, launch the signed release at 1920 × 1080, compare 24 device poses at four levels over two laps, verify the restored setting, images and steering, and check frame ns, GPU µs and memory against the named target. |
| [World project](world-project.md) | Launch a packaged 64 km² game, tune four levels at 24 CPU poses over two laps, verify six matched captures and replay the retained setting in a fresh process. Report per-level pixel errors, p50/p95/p99 in ns, peak RSS, host and resolution. Check each hardware target separately. |
| [World streaming](streaming.md) | Compare two sources and eight detail slots with a 192-cell resident control. Check collision, rendered IDs, failures, cancellation and release. Record proxy draws, peak bytes, cold load and p95/p99 CPU frame time. |
| [Placed worlds](cell-worlds.md) | Walk and fly 8 km through 1,000,000 placements twice. Check all 4,016 samples against an exhaustive control, interrupted reads, crossings, all layer masks, eviction and restart. Verify all 16 one-reader requests and the camp lamp returning on tick 9 after two failures. In a second 17-request trace require the crossing tree on tick 9 and the predicted page on tick 17. Decode both 1280 × 720 captures and require a visible change outside the labels and maps. Verify the exact owner and reader total using local type sizes. Record reserved bytes, peak reads and CPU p50, p95 and p99 with a simulated reader. |
| [Placed worlds with competing reads](cell-worlds.md#reading-placement-files-during-play) | Run 4,016 updates with a real page worker, two failed reads and an independent stream active in all four quarters. Replay the recorded replies and players in reverse order within each frame. Check all placements, memory, pending bytes, save and restart. Report owner p50, p95, p99 and worst update time. |
| [Placed world with a delayed home page](cell-worlds.md#edits-before-the-first-delivery) | Hold the first successful delivery through frame 22. Require both edits to stay hidden until delivery, appear at first visibility and persist on return, replay and restart. |
| [Placed world storage activity](cell-worlds.md#measured-file-runs) | On Linux, ask for both test files to leave the cache and measure process storage bytes before the replay. Skip the storage claim if accounting or advice is missing or fewer than 32,000,000 bytes were recorded. |
| [Instance sweep](instances.md) | Sweep 1, 1,000 and 100,000 indexed instances across camera, reflection and light. Verify stable IDs, incremental ranges, overflow, packed uploads and 36 CPU raster frames per size. With `--metal`, audit GPU-selected IDs and compare direct vs indirect images, frame p95 and device times. |
| Engine and SDK | Blood check and tests in the root and stand-alone consumer workspace, platform build and source policy. Mac also builds Prism and Alpine. |
| [Spatial mixer](spatial-audio.md) | Compare streamed and offline stereo, measure wall and room arrivals and check event timing, voice priority, underruns and buffer cost. |
| [Mixer reflection storage](spatial-audio.md#check-reflection-storage-across-blocks) | Render one PCM16 voice with a wall reflection delayed by 210 samples. After one warmup block compare eight preallocated blocks against a no-wall control. Both must allocate zero times and avoid underruns. |
| [Mixer event storage](spatial-audio.md#check-event-storage-after-a-drain) | Drain a START event, then measure a preallocated block with a second cue. Require zero allocations, no drops or underruns and the exact PCM digest. |
| [Mixer repeat limit](spatial-audio.md#limit-overlapping-copies-of-one-effect) | Play five Ember pickup cues on two sound keys with spare voice slots. Require two repeat refusals, one same-key replacement, matching reordered PCM and receipts, and zero render allocations or underruns. |
| [Speaker sample validation](live-sound.md#refuse-invalid-device-samples) | Route an Ember pickup through the device queue. Refuse a block ending in NaN or a float32 overflow, preserve queued audio, retry and require 384 callback frames to reproduce the clean PCM with zero allocations. |
| [Kiln transparency](transparency.md) | Track coverage, overdraw, weighted blend error and half-size smoke near a moving depth edge. Add Metal p95 and resource allocations with `--metal`. |
| [Slab response](surfaces.md) | Wet one slab, compare filtered PBR samples, sliding and impact filter gains with its dry twin, then reload in a separate process. |
| [Asset reload](assets.md) | Draw a skinned glTF banner, replace its texture, lose a binary reference and recover. Check dependent revisions, PCM and mip data, cooked fingerprints, resident bytes and reload latency. |
| [Release bundles](bundles.md) | Compare two clean builds and a three-chunk offline patch. Interrupt and resume across processes, roll back and measure the first playable bytes, installation size, RSS and input latency. Add four actual readbacks with `--metal`. |
| [3D physics](physics.md) | Replay 638 impacts, a swinging chain, stairs, slope and a moving platform at three fixed render rates and one jittered rate. Bound drift and penetration, check 12,800 rays, settle crowds of 64, 1,000 and 5,000 spheres and report nanoseconds. |
| [Measured machine budgets](machine-budgets.md#measure-a-machine) | Price all 30 settings of the nine CPU ladders in an exported Prism game. Check the physics digest at the selected amounts, retain raw samples and detect eight sorts in place of one for 64 lamps. Report noisy steps separately. [Repeat five pairs](machine-budgets.md#confirm-a-slowdown-on-a-busy-host) to distinguish intermittent changes. Use `rakt.calibrate fleet` for the four-station release gate. |
| [Recorded calibration pairs](machine-budgets.md#replay-the-linux-measurements) | Replay 30 saved Linux routes. Require five of five CPU and byte signals at 64 lamps, and keep the identical build and first-parent controls inconclusive. |
| [Machine budgets](machine-budgets.md) | Drive four modelled machines for five minutes with heat and changing scenes. Require p95 within each frame rate, under 1% late frames, at most one change taken back, memory within the class, a richer picture on the faster machine and the same game state on all. Match all nine choices against the controller’s time and memory totals. Report late frames against a fixed choice. |
| [Contact shadow budget](machine-budgets.md#equal-cost-steps) | Apply 60 ticks of CPU pressure in a 360-tick Valley replay. Check the selected amount every tick, all four decision times, 24 over-budget ticks versus 60 with a flat cost, 241 hits and identical collision results. All costs are modelled. |
| [Picture systems on every core](frame-crew.md#share-the-picture-systems) | Run bounced light, fog, contact shadows, reflections and upscaling on one core and on 1, 2, 4 and 8 requested workers. Compare 516,824,064 bytes of light and history per run, including warm frames. Require bit equality and zero steady allocations on the caller and inside worker jobs. Report serial and shared p50, p95 and time saved for each pass in ns. |
| [Frame crew](frame-crew.md) | Run the same 90 frames with 1, 2, 4 and 8 requested workers, with and without overlapping simulation and rendering. Require identical simulation and image hashes and report frame, idle and input times in ns. |
| [Shader languages](shared-shaders.md) | Write each calculation of the engine once for Metal, GLSL and HLSL. On a Mac require the Metal compiler to accept every one, elsewhere `glslangValidator` for the other two. Skipped without them. |
| [Surface graphs](surface-graphs.md) | Evaluate brick, water, wet leaves and car paint on 64 batches of 4,096 points each. Report CPU p50, p95 and maximum ns per batch. Require no heap calls or shader rebuilds on 256 edits, a real over-budget warning, both versions and distinct ball and mesh captures. Compare 256 paired edits with resident UVs. Compile both layouts of the four shaders where available. Check 1,048,576 readbacks per layout within 0.001 on Vulkan. For the resident layout, compare 142,736 displaced vertices and eight paired images on Vulkan, Metal and D3D12. Separate the first dispatch from warm p50, p95 and maximum. Reject a bad fourth row on Vulkan and D3D12. Reuse the Vulkan fence after simulated wait failures. Label skipped devices and software Vulkan. |
| [Shared calculations on Vulkan, software device and graphics card](shared-shaders.md#check-it) | One row for each kind of device, and the kind that is missing is skipped. Allow one dispatch, 900 groups and 2 MiB per contact stage. Run contact shadows and their smoothing on a Vulkan device for three views of 57,600 pixels. Require a mean difference below 0.0001 from the CPU and at most 10 pixels that differ by more than 0.01. Fill 110,592 fog boxes for six frames that remember each other. Require less than 0.05% difference in light, and that a wrong number in the call is noticed. Repeat it in clear air and in three kinds of very thin fog, with only finite numbers. Allow 2 calls and 32 MiB a frame. Let bounced light collect for 40 frames in a house whose door opens and in a tunnel with a moving car. Require less than 0.05% difference from the CPU, and that a sky wrong by a tenth is noticed. Allow 24 calls and 16 MiB a frame. Follow reflections for eight frames with a moving eye. Require less than 0.5% difference, at most 20 pixels where a ray met another thing, and that a probe in the wrong place is noticed. Allow 3 calls and 16 MiB a frame. Bend 1, 32 and 256 talking heads with 21,441 vertices each. Require every vertex within a thousandth of a millimetre of the CPU, and that missing expressions are noticed. Allow 4, 40 and 280 MiB. Build 57,600 pixels from 14,400 and 25,560 for 24 frames, with a change of scale, a cut and a frame that gets lost, 120 frames of a calm view, and two frames of 2560 × 1664. Compare every pixel of every frame with the CPU, the kept past included. Require finite numbers, less than 0.05% difference in light on all 145 received frames, a maximum age difference below 3 in the calm view and below 1 elsewhere, at most 20 pixels that differ by more than 0.02, and that a missing motion is noticed. Check every packed motion pair against CPU half conversion and count mismatches after motion is removed. Require one measured call and enough allocated buffer bytes for the whole payload, up to 5 or 300 MiB. Check a separate 8 × 8 edge where cubic interpolation undershoots and the two nearest motion values straddle the first half-precision rounding threshold. Build [local shadow tiles and four sun cascades](shared-shaders.md#lamps) on the device, compare each full depth buffer with the CPU and enforce the work and memory limits. Use those buffers to light 230,400 pixels with 1, 32 and 256 lamps and a low sun, and a later view with 256. Require less than 0.05% difference in light, at most 100 pixels that differ by more than a tenth, and that a wrong shadow tile is noticed. Allow 1 call and 48 MiB. Lay 10,000 marks on every pixel of three looks. Require a mean difference below 0.0001 in color, roughness and direction, at most 20 pixels that differ by more than 0.02 or show another number of marks, and that marks which are a tenth too wide are noticed. Give 32 marked points again with owners and at places that no decal can have, and require those 288 back unchanged. Of two surfaces at the same place, only the one that accepts a seventeenth mark can report an omitted mark. Allow 1 call and 40 MiB. |
| [Bounced light at large origins on Vulkan](shared-shaders.md#bounced-light-at-large-world-origins) | Compare aligned 16-wide and nonaligned 13-wide probe grids at 0 and ±16,777,216 m. The moving-door run uses the 16-wide grid and follows the door through frame 40. Every comparison checks 500 surface samples and the stored probes. Require less than 0.05% light and stored-probe error, 24 dispatches, at most 16 MiB of buffers and clean validation. The moving-door run also checks the two door positions. |
| [Bounced-light error cleanup on Vulkan](shared-shaders.md#bounced-light-error-cleanup) | Refuse the final list allocation and an over-limit dispatch in separate house fixtures. Simulate a timeout and an idle wait error after real submission, then require actual fence completion and reuse. Require the original faults, zero frame reports and clean validation. |
| [Contact shadow budgets on Vulkan](shared-shaders.md#disable-contact-shadows) | Use a single 320 × 180 gallery view. Match the normal contact-shadow tolerance and require an exact fully open mask with zero cuts or zero steps. Verify one dispatch, at most 2 MiB of buffers, and a clean validation layer for each budget. |
| [Contact smoothing bounds on Vulkan](shared-shaders.md#bound-contact-smoothing) | Compare scalar and color output on 57,600 gallery pixels. Require reach 8 within 0.01 of the CPU, and pass-through within 0.000001 at reach 0, reach 9 or alignment 1. Check finite channels, one dispatch and at most 3 MiB per result. |
| [Stationary fog on Vulkan](shared-shaders.md#fog-without-temporal-sampling) | Compare all 512 centred cells and their ray sums with the CPU across a narrow puff and a clear frame at zero and both ±16,777,216 m origins. Require exactly one fogged cell during the puff, no history after it disappears, two dispatches per frame, at most 64 KiB of buffers and a difference at most 0.00001. |
| [Stationary fog error cleanup on Vulkan](shared-shaders.md#stationary-fog-error-cleanup) | Refuse the last frame allocation and a zero-ray dispatch. Require both expected faults and no validation messages. |
| [Simulation fog on Vulkan](shared-shaders.md#fog-from-a-simulation-grid) | Compare 512 fog boxes and 64 cumulative rays per frame for a nonuniform smoke grid and its clear control at zero and both ±16,777,216 m origins. Require 4 fogged boxes in each smoke frame, none in a clear frame, zero fields outside 0.00001, two dispatches per frame and at most 64 KiB of buffers including 60 B for the grid. |
| [Simulation fog error cleanup on Vulkan](shared-shaders.md#check-fog-cleanup-on-a-failed-pass) | Refuse the last allocation and a zero-ray dispatch. Require both expected faults and no validation messages. |
| [Reflection history on Vulkan](shared-shaders.md#reflection-history-at-a-large-origin) | Move the camera by half a metre at two world origins. Compare 256 pixels per frame with the CPU, require the newly visible column to discard history, and check two dispatches and at most 20 KiB of buffers per origin. |
| [Reflection history without a normal on Vulkan](shared-shaders.md#missing-reflection-normal) | Repeat both origins with no surface normal at pixel 144 of the second frame. Require current RGB, age one, 247 retained samples on each path, no nonfinite values and clean validation. |
| [Reflection history error cleanup on Vulkan](shared-shaders.md#check-reflection-history-cleanup) | Refuse the last buffer allocation and the second frame's history dispatch. Require both expected errors and no validation messages. |
| [Boxed reflections on Vulkan](shared-shaders.md#boxed-reflection-probes-at-a-large-origin) | Match 128 probe-lit pixels at three world origins within 0.00001 in each channel. Require zero screen hits, one dispatch and at most 20 KiB of buffers at each origin. |
| [Boxed reflection error cleanup on Vulkan](shared-shaders.md#check-boxed-reflection-cleanup-on-a-failed-pass) | Refuse the output buffer and a zero-count dispatch. Require both expected faults and no validation messages. |
| [Local lamps at large origins on Vulkan](shared-shaders.md#local-lamps-at-a-large-origin) | Match 64 lit receiver pixels at three world origins within 0.00001 in each channel. Require one dispatch and at most 24 KiB of buffers at each origin. |
| [Sound on Linux](linux-vulkan.md#sound) | Mix, limit and convert two seconds of sound and send it to an ALSA device that writes a file. Require every number unchanged and the right tone. Skipped without the ALSA headers. |
| [Vulkan on Linux, software device and graphics card](linux-vulkan.md) | One row for each kind of device, and the kind that is missing is skipped. No message of the validation layer may appear on either stream, and a leak on purpose must be heard. Draw the town of 100,000 things with Vulkan and compare every pixel with the CPU. Show it in a window at three sizes, send keys and mouse, start again after giving up the device, and let the device choose what to draw. Require a clean validation layer. Skipped without Vulkan 1.3 and its tools. Software times are labelled. |
| [Upscaling](upscaling.md) | Build full pictures from frames with 100%, 56%, 44% and 25% of the pixels, with thin rails, a sign, a rolling ball and sparks. Compare with 64 samples a pixel and with stretching. Require less flicker, no trails and no new memory when the size changes. Drive the scale with modelled frame times at 30 and 60 Hz. |
| [One draw list](draw-list.md) | Look at a town of 1,000 and 100,000 things from a street and a hill. Turn off each saving alone. Require the same picture every time, and a reason for each thing that agrees with it. Report draws, triangles, memory and time in ns. |
| [Draw-list frustum on Vulkan](draw-list.md#device-frustum-candidates) | Test actual street and hill bounds at 1,000 and 100,000 slots, plus a near and far plane control. Compare every candidate and the compacted order with the CPU draw list. Check removed slots, an empty result and the unused suffix. Report four dispatches, group count, bytes and device time. A separate soft edge keeps one conservative extra. Keep software Vulkan and graphics-card evidence separate. |
| [Moving draw list](draw-list.md#move-things) | Move 5,000 of 100,000 things in every frame and swap up to 100 on 1, 2, 4 and 8 requested workers. Require the same lists on each, 0 wrong pixels in eight pictures, a hidden test that rests only from the hill, and mixed meshes that at least halve the largest jump. Report the time to change and to choose in ns. |
| [Talking faces](talking-faces.md) | Let a character speak, look aside, blink and smile. Move 1, 32 and 256 faces of 21,441 vertices with bones and shapes. Compare positions with the plain way. Require closed eyes and lips, and the right place of each vertex a frame ago. Report memory and time in ns. |
| [Light profiles of real lamps](light-profiles.md) | Read four made-up IES files and compare candela and lumen with Python. Require 1e-12 of the peak at measured angles, 1e-9 between them, and lumen within 1e-9. Require that every broken file is refused with its own code, that cut and damaged files never give unsound light, and that a short file with huge counts takes at most 4 KiB. Judge the pixels of the written picture. Report the time to read a file, for a lookup, and for 1, 32 and 256 lamps in ns. |
| [Close-up characters](close-ups.md) | Look at an original character in sunlight, by a lamp and against the light, then shake the head. Compare skin with exact sums on balls and bars. Require hair that keeps its length, stays outside the body and has still edges. Report the cost at three distances in ns. |
| [Layered materials](layered-materials.md) | Compare 20 swatches with 13,722,800 independently sampled paths twice. Require mean absolute linear RGB error at most 0.02 for each, a larger error with the studio off, no added energy and no heap allocations. Report CPU p50 and p95 in ns per 512 hits for ten cases. Separately check 64 alternating pairs of direct and selected plain draws, their selection cost, 98,304 matching RGB components and a wrong-bit control. |
| [Layered materials on a device](layered-materials.md#compare-with-the-cpu-and-traced-paths) | Compare 20,082 parts with the CPU including eight controls in two modes. Check four panel shapes and mirrored glTF samples. Require component error ≤0.001, offsets within 10 µm and at most one display code of difference. Save the matched PNG and per-variant timings. Separate software Vulkan from hardware. Select Metal or D3D12 with the corresponding desktop option. |
| [Light in real units](light-units.md) | Turn lumen into candela for a point, a cone, a flat light and a tube, and collect the light around each lamp. Require 1e-9 against closed forms, 0.5% of the lumen asked for and 0.1% of five everyday cases worked out in Python. Require that one exposure value more halves every pixel, a metered gray card at 1/9.6, PNG files that match a room drawn by a second program, and that each planted mistake is seen. Report the time to set 1, 32 and 256 lamps in ns. |
| [Contact shadows and reflections](contact-and-reflections.md) | Move a post past a rough metal ball, then turn the view away. Compare contact shadows and reflections with exact rays. Require a smaller error than without them, and no old image that drags behind. Report memory and the time of each step in ns. |
| [Bounced light](bounced-light.md) | Open a door to the sun, let dusk fall and drive a car through a tunnel. Compare the probes with random paths. Require little light behind a closed thin wall, updates only where something changed, and a still picture at rest. Report memory and update time in ns. |
| [Shiny light from lights with a size](shiny-lights.md) | Look at a floor at a flat angle under a rectangle, a disc and a ball, as metal and as varnish, in five roughness values. Compare each with random paths and with points on the real light, which must agree with each other, and with a point lamp. Read both pictures back from the disk. Require the agreed errors, no light where none belongs, and that wrong inputs are refused. Report time for 1, 32 and 256 lights in ns. |
| [Decals](decals.md) | Put 10,000 marks on a wall, a floor, a turning drum and a bending figure. Compare with asking every decal. Require marks that stay in place, nothing on excluded or hidden surfaces, a stretch limit, and the same result after storing half of the wall. Report memory and time in ns. |
| [Animation decisions and staggered poses](animation-graph.md#inspect-rejected-rules-without-allocating) | Verify the results of all 7,091 rule attempts, both 900-tick digests and allocation counts in the viewer and on worker lanes. Spread 200 distant actors over four pose phases, compare peak updates against an aligned control, and keep all gameplay state and markers identical. |
| [Animation graph](animation-graph.md) | Drive a character by data through standing, walking, running, a jump, landing, aiming and sidesteps. Decode all 900 trace rows. Check seven decisions against the incoming state and all 48 marker times, codes and locations. Require 46 alternating steps, valid clip and joint weights, bounded leg turns and a visible difference without fades. In five 34-tick windows, peak forward ankle separation must exceed 0.75 m in each. Without step marks the lowest peak must fall below 0.65 m. Compare all 180,000 actor ticks on one and four lanes near and far, including retained poses at matching detail. A changed dial must be caught. Report reserved bytes per character, zero allocations, observed workers and p50/p95 in ns against the 1.0/0.4 ms targets. |
| [Tube lights](tube-lights.md) | Light a room from a tube that runs into a wall, seen from its side and its end. Compare the tube with 27 values from SciPy, closed forms for a very long and a thin tube, all the light it gives, many samples and itself turned to 2,000 directions. Require the agreed errors, the far rule within 1%, exactly no light beyond an end, that nine planted wrong answers miss, that wrong inputs are refused and that the finished pictures show all this. Report time for 1, 32 and 256 tubes against rectangles and point lamps in ns. |
| [Fog and clouds](fog-and-clouds.md) | Move a lamp through a foggy room, switch it off and open a door to the sun. Then look at clouds from below, inside and above. Compare both with fine steps. Require no light in a closed room, little left after the lamp goes out, and the cloud cover that was asked for. Report fill and ray time in ns. |
| [Lights with a size](panels.md) | Light a room from a rectangle, a disc and a ball. Compare each with the same light as a point, with many samples and with values from SciPy. Require the agreed errors, the far rule within 1%, finished pictures that hold what was painted, and that wrong sizes are refused. Report time for 1, 32 and 256 lights against point lamps in ns. |
| [Soft shadows of lights with a size](soft-shadows.md) | Put bars, boxes, a ball and a fence in front of a rectangle, a disc and a ball, also where the horizon cuts the light. Compare the light behind them with a sum that shares no code with the engine, and the width of the soft edge with closed forms. Require the agreed errors with 16 and 256 rays, no error at all in full light and full shadow, no allocation, and that too few rays miss. Read the errors of the pictures from their files. Report time for 1, 32 and 256 lights against point lamps in ns. |
| [Many lamps and shadows](lamps.md) | Walk past 1, 32 and 256 lamps under a low sun while a cart moves. Compare short lists with every lamp and shadows with rays. Require steady sun shadows, no light through roofs, exact reach and a fixed drawing budget. Report sorting and shadow time in ns. |
| [Point shadow faces](lamps.md#point-shadow-faces) | Move a wheel beneath a steady lamp. Allow one tile to change, retain five, and compare every depth value and pixel with a fresh six-face draw. Save the matching frame as `shadow-faces.png`. Move the lamp, require no stale tile handles or leaked light at zero budget, then verify recovery. |
| [Paged sunlight, CPU, Vulkan and Metal](sun-pages.md) | Draw at most four of 32 pages a frame. Verify 48 page writes in 24 frames, 344,064 exact ray tests and 2,064,384 device samples. Report memory, frame costs, and separate software and physical device results. |
| [Desktop editor](desktop-editor.md#measure-it) | Open 10,000 objects through first paint in under 3 s. Compare two runs, 14 input operations with typed orders, nine colour and picking references, and 12 retained and rebuilt frame pairs. Report 180 group edits in ns, with zero hidden panel work. Require a fresh process to recover the last autosave after SIGKILL on POSIX. Separate Metal and X11 rows compare drawable and window readbacks. |
| [Visual level editor](level-editor.md) | Build a level from nothing with a pointer and keys, undo and redo all of it, save, reopen, play and pause. Require the same level and frames as typed operations. Report time from input to change in ns, and drawing time. |
| [Sample rate conversion](sample-rates.md) | Convert tones, a sweep and an impulse between ten pairs of rates. Require level within 0.01 dB, noise 90 dB down, no aliases, exact length and place, matching stereo, two outside references and the same result twice. Report time for ten seconds of stereo in ns. |
| [Live sound path](live-sound.md) | Walk from a meadow into a cave while the music changes, a guide speaks and the sound device is replaced. Require no gap, exact event samples and the same result twice. Report delay, mixing time and callback time in ns, also with real threads. |
| [Resampler sample validation](live-sound.md#refuse-invalid-resampler-input) | Refuse a malformed 24 kHz to 44.1 kHz Ember pickup block. Retrying the 129 clean input frames must produce the same 237 PCM output frames as an uninterrupted conversion. |
| [WAV forms](wav-sounds.md) | Read eleven mono and stereo files written by FFmpeg, SoX and Python in five sample forms and match all 1,616 samples. Handle 4,400 damaged files, and refuse each file cut at every length and every NaN or infinity. Report read times in ns. |
| [Menus in four languages](menus.md) | Complete a menu in English, German, Arabic and Hindi at 100 and 200 percent with keys and an input method. Require every letter, visible focus, contrast and one batch, and draw a sign in the world. Check that joined graphemes erase intact, control-only pastes preserve the selection and draft, and the draft cursor counts retained scalars after filtering and clipping. Check that the candidate anchor follows the caret between drafts, including after trailing spaces, the draft start during composition and the painted scroll. Paint Settings at 100%, 200% and 400% in all four languages and confirm the reported text scale matches. At 400%, require all eight glyphs of Prism’s Settings button and working selection at widths of 200, 320 and 640 px. Report frame time in ns and memory. |
| [Sealed music](live-sound.md#music) | Build a separate package that makes or changes a song or deck by hand. Require the compiler to refuse both literals and a write to each of the 11 private fields, and to allow reading the fields and setting `depth` and `gain`. |
| [Compressed assets](compression.md) | Cook color, normal, roughness and cut-out maps to ASTC and BC, slim three models and shrink streaming pages. Compare disk and memory bytes, image error, angles, positions and load time with the plain assets. Report CPU read time in ns. |
| [Curves](curves.md) | Build a mountain road with rails and posts, then move one point. Compare lengths, positions and frames with SciPy, measure spacing and seams, and require the edit to recalculate two segments and equal a rebuild. Report a 256-segment build, edit and lookup in ns. |
| [Multiplayer room](multiplayer.md) | Let 2 and 16 players share a physical room over a network that loses, delays, repeats and damages packets, with one player reconnecting. Require the exact host state at the end and shots that match what players saw. Repeat over real sockets. Report corrections, bytes, delay and host time in ns. |
| [Plurals and text tables](text-tables.md) | Choose the plural form for 3,319 whole numbers in eight languages, up to the largest 64 bit one, and match CLDR 49.1.0 each time. Fill 232 sentences, refuse 12 bad requests, and report exactly the 16 findings of 9 planted faults and none in the clean table. Report time for a single sentence and for a table of 32,760 rows in ns. |
| [Digging ground](earth.md) | Dig a crater and a tunnel through a ridge, save, reload and walk through. Require no gap at any detail level, matching contact, fallen crates, a new path and the same ground after loading. Report bytes and stroke time in ns. |
| [Color vision](color-vision.md) | Draw a harbor marked only by colored buoys and simulate three kinds of color blindness. Require 125 colors in three views to match DaltonLens exactly, three planted clashes to be found, none in the suggested sets and the reviewed capture byte for byte. Report view time in ns. |
| [Labels and PNG for pictures](picture-labels.md) | Slide labels over and past every edge of four plates of odd sizes and compare each with the same crop of the fixed 320 × 180 canvas. Read six PNG files back pixel by pixel and refuse 21 wrong inputs. Require 0 bytes of memory to draw. Report the time to draw and to pack at three sizes, the size of the file, the temporary rows and all memory allocated for one PNG. |
| [Cutscene timeline](sequence.md) | Play a 20 second scene from data, then seek, resume, skip and film it. Require the same state, frames and event order as straight playback, with every event once. Report evaluation time in ns. |
| [Pouring liquid](liquid.md) | Break a dam around a crate, pour a jug into a basin and send a waterfall from one lake to another. Require exact water totals, no drops inside solids and the expected float height and level. Report drops, squeeze, memory and time in ns. |
| [Cloth, ropes and soft bodies](soft.md) | Fold a cape on the floor, swing a crate on a rope and pull a soft block through a narrower door. Require no cloth passing through itself, bounded stretch and volume error, correct pulls and an exact repeat. Report time for each in ns. |
| [Exposure and motion blur](camera.md) | Walk from a cave into sunlight, then pan past a railing with a lamp in hand. Compare the blur with film sampled at 64 moments a frame, and exposure at 15 and 60 Hz. Report errors, changes of direction and CPU time in ns. |
| [Shoulder camera](camera.md#keep-the-camera-clear-of-walls) | Drive the same five-minute shoulder route twice at 60 simulation ticks per second. Require 4,560 clipped ray poses, zero clipped boom poses, 60 recoveries and no outward step above 80 mm. Require a 2 m arm when leaving a tangent wall, a zero arm when moving into it, and rejection if a second obstacle penetrates the pivot. Report route time in ns. |
| [Camera near-plane clearance](camera.md#clear-the-projected-near-plane) | Replay the 18,000-tick shoulder move with a shifted wide lens. Compare the actual near-plane corners against a wall. Require 4,800 clips in the fixed-radius control, zero with projection clearance, 60 recoveries and 18,000 matching fitted poses. |
| [Gameplay camera blend](camera.md#blend-between-gameplay-cameras) | Switch among five rigs at fixed ticks with direct cuts and smooth blends. Require the five exact clear-space keys, eye steps at most 45 mm, yaw steps at most 14 mrad, zoom steps at most 0.875 px and 241 identical swept poses against a wall with zero clipping. Report CPU route time in ns. |
| [Gameplay camera priority](camera.md#select-a-gameplay-camera-by-priority) | Offer five rigs over 96 fixed ticks. Reverse the offer order at a priority tie and interrupt a blend. Require zero tie flips, four intended switches, an eye step at most 125 mm and 96 exact replay poses. Check that interrupting a moving rig starts at its current sampled eye. Report CPU route time in ns. |
| [Group camera framing](camera.md#frame-a-moving-group) | Render two actors over a 120-tick spread and reunion. Require the fixed camera to lose the second actor 35 times and the group camera to retain both actors inside a 10% screen inset on every tick. Require 120 matching replay poses and ID counts, return to the authored eye, and no more than 6 m of pullback. Check five native world-origin cases for rounded eye movement and near clearance. Require one translated fit each at 0, 4,096 and 16,777,216 m, a finite measured pullback near 1.1 m, and both movement-budget and far-plane refusals at the shifted positions. Report the CPU route time in ns. |
| [Group camera at a wall](camera.md#frame-the-group-at-a-wall) | Render the 120-tick group route with a wall behind the camera. Compare a fixed focal length to bounded widening after the same projection boom. Require 15 lost-partner ticks to become zero, both actors and their spheres inside the inset for all 120 ticks, 75 blocked views with zero lens sphere contacts, and the same eye at the widest pose. Require 80 mm maximum outward travel, restored authored eye and focal length, and 120 exact replay poses and ID counts. Report CPU route time in ns. |
| [Group camera target occlusion](camera.md#check-group-sight-lines-before-selecting-a-view) | Move the partner behind a pillar over 120 ticks. Require zero hidden-partner ticks after 37 in the frustum-only control, 63 ticks at the alternate eye, a return to the preferred view, and all 120 replay eyes and actor ID counts identical. Report CPU route time in ns. |
| [Group camera partial cover](camera.md#check-partial-cover) | Compare center rays and five sight samples at the low wall. The center-ray check keeps the preferred eye at X = 0 m with less than 75% of the partner's pixels. The five-sample check picks the alternate eye at X = −2.2 m with all of its partner pixels. Use an unobstructed render from each eye to measure coverage. |
| [Open ocean](ocean.md) | Raise wind waves, sail through them, turn across the boat's own wake and run up a beach. Compare wave height with its spectrum, look for tile seams and require the same trip at 30 and 144 Hz. Report wave, ripple and query time in ns and memory. |
| [Sun, moon and stars](sun-moon-stars.md) | Place the sun, the moon and 47 stars for 26 dates and places from 1900 to 2100 and compare them with Skyfield. Require errors below 0.02° for the sun and stars, 0.05° for the moon, 0.002 for its lit share, 1° for its lit side, 0.001° for stars without aberration and 20 km for the moon's distance, the same answer twice and nine refusals. Report the time of a whole sky and of one star in ns. |
| [Breaking objects](shatter.md) | Cut a wall and an arch into sealed convex pieces, hit the wall twice and knock the legs from under the arch. Require exact volume and mass, repeatable pieces and an identical end after a restore. Report freed pieces and physics tick time in ns. |
| [Disk streaming](residency.md) | Fly and jump past 27 MB of assets with 1.5 MB of CPU and 1 MB of GPU space, slow and failed reads and one damaged asset. Require both budgets in every tick, correct bytes and an exact replay. Report missing detail, bytes read and game thread time in ns. |
| [Skin weights](skin-weights.md) | Weigh a simple body with two close legs, closed, with holes, with 109,312 points, and both of the first two turned by 45 degrees, and bend it through 20 poses. Require sums of exactly one, repeated results, four refusals, no edge over 3 times its rest length and less weight across the gap than straight distance. Report time in ns and the weight across the gap against its target, which is not met near the crotch. |
| [Skin weights by sight](skin-weights-sight.md) | Weigh the same body with `rakt.sight` and with `rakt.weights`: closed, with holes, with 109,312 points, at the tilt where cells miss the stretch target, with holes and a root on the ground, and with open and lined trousers and shirts. Require sums of exactly one, repeated results, four refusals, less weight across the gap than cells, no body edge over 3 times its rest length except with the root, and open clothes within 50 mm of the skin. Report time in ns, the gap against its target, which is missed, and how far lined clothes drift. |
| [Railway loading](travel-loading.md) | Read 128 MiB of terrain from four freshly cooked files using background workers. Require a source-matching digest, a 16 MiB in-flight payload bound, two recoveries and a detected priority reversal. Recount the paired image differences. Reconcile setup and update spans, caller heap and buffer copy counts, and the time spent sampling terrain and recording the trace. Report MiB/s, setup and load time, p50/p95/worst game-thread work in ns, both sampling peaks, misses at 60 Hz and target status. |
| [Railway storage reads](travel-loading.md#reading-the-same-packs-from-storage) | Ask Linux to discard the four test packs, check process storage-byte accounting, and repeat the railway checks with a fresh trace and the same state. Report the 0.5 ms and 60 Hz verdicts. |
| [Streamed mesh, texture, clip and sound](travel-loading.md#following-a-level-into-the-game) | Recover a damaged read, reject a stale transfer, render a banner and match 60 poses and 24,000 frames from the mixer to the unstreamed bank. |
| [Streamed draw on Vulkan](travel-loading.md#following-a-level-into-the-game) | Refuse undersized destinations, upload two mesh and texture pairs, and compare 115,200 rendered pixels against the CPU. Report software and physical devices separately under validation. |
| [Layered navigation](routes.md) | Send 200 people of three sizes over a bridge, under it and through a door that closes. Require every arrival, no wall contact and bounded overlaps. Report replans, rebuilt tiles and CPU time in ns. |
| [Vehicles](vehicles.md) | Lap a car over dry stone, wet stone and ice, cross a wake by boat, and take off and land a plane in a crosswind. Require one identical end state at 30, 60 and 144 Hz and report the cost of each vehicle in ns. |
| [Music on the beat](music-on-the-beat.md) | Ask for battle music in the middle of a bar. Require it on the exact frame of the next bar, frames that match the battle played alone after the fade, a step at the change no larger than those inside the music, and the same output in blocks of six sizes. Play an hour and compare 215,816 beat positions with exact fractions. Require 17 refusals and no allocation while playing. Report the cost of two songs with eight layers as a share of one core. |
| [Smoke and fire](smoke.md) | Fill a room that has a door while a paddle turns, then seal the door. Require balanced grams, no smoke through a wall one face thick, a flame and better mixing with the paddle. Report leftover flow, cells, memory and step time in ns. |
| [Mapped glTF surface](models.md#sample-an-imported-material) | Cook five map slots into three shared PNG mip chains and sample a skinned banner on the CPU. Check channel factors, mirrored normals, missing resources, dark emission and resident bytes. |
| [Ceramics](mapped-scene.md) | Compare four glTF finishes under moving lights, isolate four map features and check coarse to fine residency. On Vulkan measure ten sets of 230,400 receivers and verify reuse after simulated wait failures. On Metal compare each sphere with the CPU, time 80 live presentations and reject stale tangent frames on both upload and rebind. |
| [Mixed glTF wrap modes](models.md#sample-an-imported-material) | Sample one tangent normal at three UVs on mip 3. Report X and Y in parts per million. Require a sign flip across mirrored U and the same normal across clamped V. Compile the scene shader in a separate check on macOS when the Metal compiler is available. |
| [Model import](models.md) | Load four models, including a Blender export, from JSON and GLB. Compare 34 poses and nine pictures with three.js, and load 1,600 damaged files. Report the largest position difference, pixels that differ and import times in ns. |
| [Gray and palette PNG](models.md#png-pictures) | Read ten pictures with 1 to 8 bits per pixel and match Pillow's checksum of every pixel. Handle 4,000 damaged files with repaired checksums. Change the unpacked rows of 4,000 more and require Pillow's pixels or a refusal. Refuse each file cut at every length. Report read times in ns. |
| [CPU buffers](../bench/portable.blood) | Seed 213 changes the color, depth or object count or the height in 64 trials. Reject draws, halos and PNG capture before changing a plane or collecting vertices. Restore the same view and require a triangle at the center with RGB 12, ID 7, reciprocal depth 1, 60 vertex bytes and a nonempty PNG. |
| [Ground inputs](ground-inputs.md) | Seed 213 changes grids, height samples and queries in a separate game. Require 256 rounds, 2,816 rejections, 2,816 valid controls, 256 repairs, all 3,932,160 indices, a restored 1280 × 720 view and at least 20,000 changed fallback pixels. Recount the pixels from both PNG files. Report p10, p50, p95 and maximum batch time for 64 × 4,096 valid vertices, height lookups and surface queries each. Require zero allocations and matching sums. Compare the 1% target separately on the same host. |
| [Hot paths](hot-paths.md) | Run contacts, animation, skinning, particles, culling, mixing, bounced light, fog, contact shadows and upscaling for 240 warm frames each. Require zero heap allocations and a positive p10 at or below p50. Report p50, p95 and p99 in ns. |
| [Reviewed baselines](hot-paths.md#catch-a-regression) | Compare 57 machine-independent counters, including draws, triangles, uploads and allocations, with reviewed ceilings. A separate nightly step compares speed with the last main revision that passed, on one machine. |
| [Rigid shapes](physics.md#boxes-capsules-hulls-and-terrain) | Tumble 60 crates, capsules and wedges down triangle terrain past a stack of ten crates. Match three render rates and bound stack drift, overlap and terrain clearance. Report step time in ns. |
| [Joints and motors](physics.md#hinges-sliders-motors-and-breakable-joints) | Swing a crane load into a stack, push a crate with a powered door and overload a chain. Match three render rates and a saved world, and bound anchor error, hinge overshoot and energy. |
| Games, physics and audio | [Last Light](last-light.md) must match the six poses and rescue at tick 390. Gate, Ember, Bell and Panorama replay recorded ticks. The suite also exercises contacts, bounce, audio and the intentionally broken bell. |
| Camera and renderer | Five inspection passes, reference PNGs, a focus error, distinct pinhole and lens shots, and Watch and Takeover captures. |
| Agent | The MCP project probe tests the former 4 KiB boundary, the 64 KiB limit and a wrong package name. The independent [wire client](../qa/client.blood) compares three CLI and MCP transcripts. It checks the Last Light route and [inspects a disappearing instance](agent.md#inspect-mesh-detail) without starting a game. |
| [Mesh detail](detail.md) | A 300-pose warmup and four measured laps over 10,000 bounds. Timing in ns covers one entire selection call. All 12 million classifications must be accounted for with zero selection allocations. History setup is separate. The approach and retreat must match the published sweep. |
| [Vegetation](vegetation.md) | Walk from grass to the summit and reverse tile arrivals. Verify 32 placement hashes, 27 paired CPU poses, ground contacts, hand placements, collisions, bend and wind. Measure silhouette loss, draw batches, memory and p95 draw time. |
| [Visible indices](detail.md#submit-visible-triangles) | Run `blood run rakt.measure_visibility` on the same 10,000 bounds. Look forward from (0, 12, 270) and turn 180° at 1920 × 1080. Each coarse, medium or fine marker has 1, 2 or 4 triangles. Resident, culled and adaptive byte counts must match the selector totals in both views, with zero allocations for pre-sized appends. The reversed view must submit fewer markers. Counts measure CPU submission work, not frame time. |
| [Presentation clock](#presentation-clock) | Synthetic timestamps in an independent consumer. A cut and a skipped presentation break the timeline. Only the injected hitch exceeds one 60 Hz period. A backwards input sample disqualifies both the full and warmed trial. A marked backwards simulation tick preserves within-segment intervals. Zero and absent GPU counters give identical incomplete reports. |
| [Look graph](looks.md) | Three presets over seven frames. Require 561,600 identical off pixels, twelve independent node disables, editor persistence, HDR, cuts, resize and distinct captures. Record passes, targets, bytes and elapsed ns. On Metal compare display channels against the portable reference and report available GPU µs. |
| [Frame attribution](frame-attribution.md) | Compare traced and untraced frames in 100 matched rounds. Recompute p50, p95, p99 and raw and wait-adjusted rankings from two saved Metal runs. Check the timeline, CLI and MCP. With `--metal`, repeat with a large upload, full-resolution reflection and 600 GPU intervals. |
| [Shot export](film.md) | Resume a ten-frame range spanning a burst and a cut at 24 and 30 fps. Require all 80 PNGs and 20 clock files to match uninterrupted exports byte for byte. Report render and output time in ns and process peak RSS in bytes. Repeat on Metal with `--metal`. |
| [Recorded pacing](agent.md#test-a-frame-budget) | Check the 30 and 60 Hz completion budgets, one-frame miss boundary, worst-frame neighbourhood and failure exit codes using existing recordings. The isolated Prism test injects a hitch into a clean control. |
| [Rolling pacing](agent.md#find-clusters-of-late-frames) | Scan 2,160 recorded completion intervals per profile at 30 Hz. Verify the first worst 30-frame window, three paced misses versus 30 with sync, the allowance boundary and invalid widths. Prism compares equal totals with different clustering. |
| [Static mesh reduction](reduction.md) | Bake three budgets for two surfaces. Check locked edges, winding, distance samples and tier sizes. Compare 181 paired 720p camera poses with a one-pixel limit. Report one sheet bake and the complete selection sweep in ns. |
| [Moving mesh detail](reduction.md#render-the-transition) | Compare full and adaptive camera velocity, silhouettes and light depth across 83 poses. Require 84 matched returns, two history resets and no lost feature beyond one pixel. On Metal, test 2,073,600 coverage choices against isolated tiers, report GPU microseconds and retain paired images under `mesh/` in the run directory. |
| [Recorded frame trace](agent.md#inspect-a-slow-frame) | Join both stored 2,160-frame completion traces by frame, check worst and explicit lookups, lap rollover and invalid inputs. The independent QA client compares [MCP](agent.md#query-a-recording-over-mcp) with the CLI for paced peak, paced 794 and sync 541, and checks rejection at 2161. No live GPU measurement. |
| [Stable surfaces](#check-stable-surfaces) | Follow opaque surfaces through the moving fence route. Reject one lost surface, one depth jump and one flash without flagging the clean route. Synthetic CPU data. |
| [Reproduction windows](replay-windows.md) | Record 56 offline frames and extract two-tick examples for a hole, depth jump, wrong mip, held RGB, jitter and a flash. Verify deterministic replay, the clean control and camera drift at matched local and distant origins. |
| [Temporal route and hitches](replay-windows.md#timing-and-imagery-from-the-same-attempt) | Join 1,064 CPU-rendered attempts to supplied receipt clocks. Catch eight visual faults, a 100 ms hitch and a 101.002 ms input delay. Keep cuts and gaps distinct. |
| [Flashes without prior images](replay-windows.md#flashes-without-prior-images) | Inspect the first image, a cut and a return after a gap. Replay each one-frame flash twice. Ignore the skipped image and accept a matching bright cut. |
| [Temporal image sequence](display-sequence.md) | Check 281 CPU-rendered attempts against an independent lap, separate a held image from a 64 ms synthetic hitch and reopen the saved reports. |
| [Bridge and timber](fracture.md) | Remove a pier, break a trunk at two heights, replay in a fresh process and measure worst update time. Compare supports, collision, walkable spans, events and fragment limits. |
| [Temporal fence](temporal.md) | 56 frames at three speeds with a four-frame pan. Compare native and reconstructed light against 64 samples per pixel. Require less error and shimmer in fast motion with trails on fewer than 2% of uncovered pixels. CPU reference only. |
| [Temporal fence on Metal](temporal.md#reproduce-the-gpu-check) | At two speeds and two input sizes, require less shimmer than both the native and matched spatial controls, lower pre-pan and pan error than native, and trails on fewer than 2% of uncovered pixels. Check 12 history transitions, 56 presentations and GPU p50 and p95 in µs. The portable suite validates the saved report only. |
| Courtyard CPU and geometry | 30 frames at each software render size, exact indexed reconstruction and 30 upload samples. Resident and per-frame bytes are separate. |
| [Particles](particles.md) | Run sprites, planar meshes, trails and ribbons with 10k, 100k and 1M particles on screen. Check emitter bursts, contacts, compaction, camera cuts, per-pixel overdraw, CPU time and peak RSS. With `--metal`, verify indirect draws and resource restoration and record device times. |
| [Forest seasons](seasons.md) | Compare dry and wet forest growth, spread limits, harvest and regrowth per hectare. Verify exact catch-up after 84 unloaded ticks. |
| [Prism opacity](cutout.md) | Preserve nearest-sample opacity coverage and compare IDs, color and depth on two masked planes in front of a cube in both draw orders. |
| [Prism](metal-consumer.md#switch-detail-while-keeping-vertices-on-the-gpu) | Swap indices while keeping vertices, draw only the sky, reject invalid indices and restore the original image byte for byte. |
| [Indexed program warmup](variants.md) | Deduplicate a four-use route in two slots. On Metal, compare the first load to a cache hit, verify eight frames and test both source replacement and build invalidation. |
| [Variant miss feedback](variants.md#feed-fallback-requests-into-the-next-cook) | Select three cold fallbacks in the standalone SDK. Keep both build and pass keys with counts in first-encounter order, then verify both enter the next plan. |
| [Variant catalog positions](variants.md#load-a-large-catalog) | Retain 63 sources from the tail of a 65,536-entry catalog. Verify every position in first-use order and reserve the fallback for missing and over-budget keys. |
| [Level program cook](program-startup.md#run-the-independent-game) | Rank five shader uses, retain two passes, replay 120 requests and feed two receipts into a second cook. Require 60 fallbacks on the first plan and zero on the next. |
| [First shader use on Vulkan](program-startup.md#run-on-vulkan) | Check 20,908,800 pixels across cold, warm and installed processes. Verify six loading controls and the submitted fence after failed waits in a separate run. Require one background source build on cold and none later, clean validation, all three priming draws within the two-second start and every foreground draw at most 33 ms. Separate software and hardware. |
| [Precompiled libraries on Metal](program-startup.md#run-on-a-macbook-air-first) | Check three pending Metal drawables against independent references, including one deliberately wrong camera. Cook and load three libraries. Compare both 120-frame routes to the cold captures. Require two strict pipeline hits from the game bundle. Check all loading and play submissions against 33 ms and full startup against two seconds. |
| [Program archives](variants.md#background-loading) | Check byte limits and cache identity. Launch separate fresh and warm Prism processes on Metal, compare 240 live frames, require two strict archive hits, verify matched material and fallback images and exercise invalidation and cancellation. |
| [Packaged program archive](variants.md#package-a-compatible-archive) | An exported Prism consumer validates the installed archive pair, prefers a matching local copy and refuses mismatched identity, excess bytes, truncation, a link and a missing file. Report the selected bytes and identity. |
| [Prism opacity on Metal](cutout.md#metal-geometry-pass) | Check 80 images across views, mips, draw orders and sizes, then collect 120 moving camera GPU times and verify atlas reuse and replacement. |
| [Cutout materials](cutout.md#per-material-scene-masks) | Count passing texels at four levels for two independent cutoffs. On Metal compare 64 resolved images to opaque geometry with physical gaps, including isolated shadow and reflection views. Verify that 120 moving frames reuse the atlas and geometry. |
| [Alpine Pass](#alpine-pass) | Compare three geometry modes in both orders and check the images at four poses. |
| Last Light on Metal | Paired rescue captures and 192 GPU timestamps per lighting condition at 720p. |
| [Courtyard on Metal](platforms.md#courtyard-frame-pacing) | 30 offscreen submissions and 2,160 live frames per sync setting. Inspect p95 frame interval, counts above 33.3 ms and how often the window had focus. |

A pass means the stated checks succeeded. Timing is an observation. A GPU timestamp covers device work, submission measures CPU work to send a frame, and the live interval includes scheduling and display waits. Compare the same metric on the same hardware, resolution, build and settings. Look at the slowest 5% as well as the median.

## Grove ridge control

After the [instance sweep](instances.md#view-across-a-streamed-cell), inspect
`grove-ridge.png` and the `ridge_visible` field on the 100,000-instance row.
Outside the 36 timed frames the CPU must select all 100,000 IDs with the
far plane at 8 km and none at 100 m. The image uses simplified trees.
The count measures frustum selection before pixel coverage or occlusion.

## Alpine Pass

[Full detail](evidence/alpine-full.png) · [Adaptive detail](evidence/alpine-adaptive.png) · [Scene source](../examples/consumer/alpine/main.blood)

| Full detail after culling | Adaptive detail |
| --- | --- |
| ![Full-detail trees along the river](evidence/alpine-full.png) | ![The same river bend with three mesh tiers](evidence/alpine-adaptive.png) |

The fixed flight crosses 256 terrain chunks, 22,074 conifers and 2,442 rocks. All modes share the same shader, camera, 1920 × 1080 target and 101,275,648 bytes of vertex data. **Resident** draws every fine mesh. **Culled** drops objects outside an expanded view and keeps fine detail. **Adaptive** also selects from three index ranges per mesh. Compare the latter two to isolate the benefit of mesh detail.

With display sync off, each trial covers four stretches of the route. Discard 20 warmup frames and measure 75 per stretch, then repeat in reverse mode order for 1,800 measured frames. The frame clock includes selection, index preparation, uploads and waiting for Metal. The JSON separates those costs. At four fixed poses, the culled and resident PNGs must be byte-identical and the adaptive frame must differ. Inspect the images for lost silhouettes and abrupt transitions. Pixel differences alone cannot establish visual quality.

### Measured results

The [full desktop run](evidence/benchmarks.md) on [72270f4](https://github.com/notakshayp/rakt/commit/72270f4ad86730052756bdca8a378d23c9826957) passed 30 checks on an Apple Silicon Mac. This is the recorded rendering baseline. Later additions to the portable suite are shown in the nightly runs.

| Mode | Mean triangles per frame | Median frame time, forward / reverse | p95 frame time, forward / reverse | Index bytes uploaded per 300 frames |
| --- | ---: | ---: | ---: | ---: |
| Resident | 7,858,965 | 23.594 / 25.267 ms | 34.266 / 32.546 ms | 0 |
| Culled | 3,567,505 | 22.131 / 21.568 ms | 45.115 / 46.917 ms | 2,568,603,828 |
| Adaptive | 877,881 | 19.695 / 19.479 ms | 34.783 / 27.257 ms | 632,074,704 |

Adaptive detail reduced triangle submissions by 75.4% versus culling alone. Its median frame time fell by 11.0% in the first comparison and 9.7% in the reverse comparison. The first adaptive p95 still exceeded 33.3 ms.

The separate 720p courtyard missed 33.3 ms on 1,364 of 2,160 intervals with display sync on and 410 with it off. Only 429 and 338 frames respectively had window focus. Repeat in the foreground before using these numbers for a frame budget.

The terrain and materials are procedural. Tier switches can pop and the river uses approximate reflections. Changing indices cuts the amount drawn while keeping all vertex data resident. These timings do not establish a sustained frame rate.

## Play the standalone example

On an Apple Silicon Mac, run `blood run rakt.bench`. Copy the **Play with** command printed by the runner or open **Alpine.app** beside the run's report. It is a locally signed build of the [standalone consumer](../examples/consumer/alpine/package.blood). No separate project setup or downloaded scene assets are needed.

1. Follow the 30-second river flight. Read the triangle count, tier counts and GPU time in the window title.
2. Press **P** to enter free flight. Move with **WASD**, descend with **Q**, rise with **E**, and look by dragging or using the arrow keys.
3. Stop moving and press **L** to compare fine and adaptive meshes at the same pose. Watch the distant trees, rock silhouettes and title bar.
4. Press **P** to resume the route, **R** to restart it or **Esc** to exit.

## Add a check

Extend the [portable checks](../bench/portable.blood), [fixtures](../bench/fixtures.blood) or [Metal checks](../bench/metal.blood) in Blood. Include a deterministic input, the units and sample count, validation for missing data and a row in this guide. Use the common report writer. Link the nightly summary or a revision-specific report from the pull request and state which hardware checks were skipped. Keep raw outputs under `out` and only publish reviewed evidence. Older individual experiments are in the [verification journal](status.md).

## Adaptive quality

The [Valley route](valley.md) compares 640 live software frames, 16 paired captures, gameplay probes and target memory with the controller enabled and disabled. See **Measured quality** in the shared report. The [graphics preview](valley-graphics-preview.md) checks both tier choices, rollback, memory admission and collision independently at the same pose. It requires zero heap allocations for a preview above the target budget and keeps the confirmed tiers and capture after 24 quiet samples. **Valley starter preset** checks [first-frame target demand](valley-starter-preset.md) against the actual camera and light buffers, plus a budget that cannot admit even the smallest preset. **Valley starter ladder** verifies that startup reaches a third authored preset and renders the same first image and collision as the original two-tier example.

Run `blood run prism.quality_route` in the standalone export or `blood run rakt.bench` at the root. The [fixture](../examples/consumer/prism/quality.blood) replays the same 360 ticks with fixed and adaptive settings at both 30 and 60 Hz. It models 60 frames of shading pressure, 60 light frames, then the same pattern for CPU work and for a 48 MiB streaming burst.

These are deterministic **model predictions**. Neither duration nor residency comes from the host. Use the fixed mode for a reference and compare matched device captures before picking a shipping profile.

| Profile | Missed deadlines | Frames over 160 MiB | Frames to recover after GPU, CPU and memory pressure |
| --- | ---: | ---: | --- |
| Fixed, both rates | 120 | 60 | No change |
| Adaptive, 30 Hz | 6 | 6 | 12, 12, 28 |
| Adaptive, 60 Hz | 20 | 6 | 28, 28, 28 |

Read `p95_us`, `peak_bytes`, zero-based change ticks, and `reversals` in each result. A reversal here means dropping quality in the light phase or raising it during a heavy phase. The first burst frame can exceed the byte limit before the next decision. Peak usage can stay the same even if fewer frames exceed the limit. At tick 240 the incoming settings take 183,975,936 bytes. The next tier takes 170,168,320 bytes on ticks 241–245. After four settling ticks the controller takes its second step at 245. Tick 246 is the first under budget at 157,679,616 bytes.

### Check the decision against recorded Metal intervals

The portable suite also replays both 2,160-frame courtyard captures. It passes CPU preparation, GPU time and the completion interval separately. Memory stays fixed at each recording's sampled Metal peak against a 64 MiB limit. This tests a decision with historical inputs. No frames are re-rendered.

| Recording | Target | Late intervals | CPU preparation over target | GPU over target | Quality drops |
| --- | ---: | ---: | ---: | ---: | ---: |
| Paced | 30 Hz | 8 | 2 | 0 | 0 |
| Sync | 30 Hz | 873 | 1 | 0 | 0 |
| Paced | 60 Hz | 1,163 | 2 | 0 | 0 |
| Sync | 60 Hz | 2,131 | 5 | 0 | 0 |

The CPU spikes are isolated and the GPU never exceeds the frame period. The controller reports the misses and leaves quality alone. The test cannot explain all remaining wait time. Each JSON row lists late intervals and CPU spikes at 30 Hz, followed by the same two counts at 60 Hz.

### Using the controller

1. Give [`rakt.quality.controller`](../engine/quality.blood) shading and geometry lists from best to minimum. Pixel limits are fitted to the output aspect ratio. Resolution, shadow width, effect amount and visual foliage density may decrease. Higher LOD percentages raise the screen size needed for a finer mesh. A one-entry list locks that group.
2. Start with `settings`. After each completed frame pass `observe` measured frame duration, CPU work excluding sleep and GPU waits, optional GPU execution time and tracked bytes. Costs can overlap. Use `None` for unknown GPU timing. Missing timing prevents recovery. A zero frame duration or an explicit zero GPU time returns `None` without changing state.
3. Apply `next` to future rendering only. `visual_detail` scales a visual mesh policy. Use the same simulation, world, input and collision meshes for every tier. The game owns the render targets and transitions. Validate peak overlap before allocating or replacing resources. The controller is reactive and cannot prevent allocation failure.
4. Inspect the three pressure flags, `missed`, `at_limit`, `changed`, `restoring` and `cooldown`. By default three consecutive overruns lower one tier. Memory pressure gets the first eligible step, shading first. Four settling frames follow any change. Twelve consecutive on-time frames at or below 80% CPU and GPU budgets and about 90% memory restore one tier. Fixed mode reports pressure without changing the authored reference.

## Presentation clock

Run `blood run rakt.bench` or `blood run prism.presented --release` in the [exported SDK](visibility.md). The [eight-frame control](../examples/consumer/prism/presented.blood) has zero misses. Delaying only frame 38 by 48,000 µs leaves four usable intervals, one miss and a 64,000 µs peak at tick 4. Input delay p95 is 56,000 µs across five known samples. These are synthetic checks for [#67](https://github.com/notakshayp/rakt/issues/67). The recorded courtyard reports measure completion and cannot supply these clocks.

Pass consecutive, positive frame IDs to [`rakt.timing.presented_route`](../engine/presentation.blood). Include a row for every attempt. Use actual presentation times and the corresponding input sampling times in microseconds on the same monotonic clock. Mark the first frame after a cut. Use `.None` for a skipped presentation or unknown input. Input delay measures sample to display, excluding any delay before sampling.

The report preserves frame IDs and simulation ticks. Mark a playback restart or backwards seek with a cut, including when its drawable was skipped. A cut suppresses the incoming interval. A skip suppresses both adjacent intervals and has no input delay. Two presentations can share a simulation tick. Check skipped counts alongside misses. Each interval strictly above the period rounded up to a whole microsecond counts once. The sustained trial applies the same boundary to its p95 budgets. Nearest-rank percentiles use only known values. The first longest interval wins ties. Unknown delays remain null, including the entire input summary when no sample is known.

The query rejects missing frame IDs, non-increasing presentation times, backwards input samples, input after the corresponding presentation, rates outside 1–1,000,000 Hz and routes without a usable interval. Known input samples may tie at microsecond precision. Queued input can precede the previous frame’s presentation. A cut or skip keeps the same clock. The query runs offline and does not collect device timestamps.

The same fixture reports `input_clock` for a three-frame recording. The control has equal input timestamps, increasing presentation times and `clean_complete: true`. Changing only the second input from 10,000 to 9,500 µs must report `rejected` in both `reversed` and `reversed_warmup`. The warmed trial drops the first frame from its statistics while still checking the input clock across that boundary. On the previous revision both malformed trials reported `complete`.

The early-presentation control changes only the first display timestamp, from 15,000 to 9,999 µs, while leaving its input at 10,000 µs. Both timestamp streams still satisfy the ordering rules across frames. The full trial already rejected this receipt. The warmed trial previously reported `complete` after discarding it. Both `early_presentation` and `early_presentation_warmup` now report `rejected` in the portable fixture. This does not measure a device clock.

Run `blood run prism.presented_warm_input --release` in the exported SDK to check a missing start anchor. Copy the fixture into an SDK from [41aef92](https://github.com/notakshayp/rakt/commit/41aef926744a0ccc3f0304c9e7c97c8add2f1b55) for the earlier result, which returned null for the whole warmed summary. The new result retains three 16 ms intervals and three known 500 µs input delays when only the first retained input timestamp is missing. Skipping the first retained presentation too leaves two intervals. In both cases `first_display_us` is null and the warmed run is incomplete. The complete control and clock-order rejection still pass. These are supplied timestamps for [#67](https://github.com/notakshayp/rakt/issues/67).

The same fixture separates two presentations with a missing receipt and drops the final presentation. When run against [df9530a](https://github.com/notakshayp/rakt/commit/df9530a3cb5fd561cda834996c878e5081680b79), `no_adjacent_presentations` is null. With the diagnostic summary, the two known 500 µs delays and 32 ms span remain. The interval count and worst-frame field are zero because no adjacent pair can be ranked. Both pacing verdicts are false. The ordinary route analyzer still requires at least one interval.

### When no pair can measure pacing

In the [standalone SDK](metal-consumer.md), run both Prism fixtures with Blood 0.0.19.

```sh
blood run prism.presented --release
blood run prism.presented_warm_input --release
```

The first fixture supplies presentations at 21 and 53 ms with a skipped attempt between them. On [19edc4b](https://github.com/notakshayp/rakt/commit/19edc4b968a34e0df3023bdf848f5ae5d762c48c), `display_endpoints.no_pair_rejected` was false. The corrected Linux result is true. An ordinary `rakt.trials.analyze` call needs one adjacent pair. Restoring the middle presentation while keeping Prism’s cut yields one interval. Without the cut, the three consecutive presentations yield two intervals. The native test also puts cuts between all three presentations. Even with zero skips, those cuts leave no interval to measure.

The second fixture exercises `after_warmup`. Its `no_adjacent_presentations` summary still reports `span_us = 32000`, two 500 µs input delays, zero intervals and false for both budgets. Even with a zero-length warmup, that API keeps the diagnostic summary.

![Five supplied attempts with three skips and two isolated presentations](evidence/trial-pairs.gif)

**Limits.** The animation steps through supplied CPU timestamps at reduced speed. Display hardware and live frame pacing remain unmeasured.

The `tick_segments` control uses ticks 18, 19, 3 and 4. The previous analyzer counted the unmarked reset as a 64,000 µs hitch at frame 3. It now refuses that route, including when the reset frame has no presentation. Marking the reset as a cut gives two 16,000 µs intervals with zero misses. The repeated-tick control gives three 16,000 µs intervals. These are supplied timestamps.

The `cadence` control uses six intervals per rate. On [31dec785](https://github.com/notakshayp/rakt/commit/31dec7859b52fd7c34a8e89ec6c754187b8aad9b), nominal 30 and 60 Hz stamps reported two and four misses. Both rates now report zero misses and pass their corresponding sustained-trial p95 budgets. Moving the last presentation to 33,335 µs or 16,668 µs after its predecessor produces one miss. The 50 Hz control passes at 20,000 µs and misses at 20,001 µs. The fixture supplies quantized timestamps and does not measure display hardware. The [archived Metal warmup summary](evidence/program-recheck-warm.json) has a 33,334 µs p99 interval at 30 Hz. Individual stamps and a new foreground M5 trial are separate evidence.

Call `rakt.timing.longest_display_miss_streak` on the result of `presented_route` to find the earliest longest sequence of consecutive misses. The first and last frame IDs identify the presentations ending the late intervals. Cuts, skips and on-time intervals end a streak. A clean route returns null.

Run `blood run prism.presented_streak --release` in the exported SDK. In the previous analysis, both the spread and burst cases returned two misses and a 20,000 µs p99. The new query identifies one consecutive late interval ending at frame 32 in the spread case and two ending at frames 34–35 in the burst case. In the six-late-interval control, marking frame 34 as a cut reduces the longest streak to three. Skipping that frame reduces it to two and the earliest tie wins. Quantized nominal 30 and 60 Hz receipts both return null. The fixture uses supplied clock samples for [#67](https://github.com/notakshayp/rakt/issues/67).

The `display_endpoints` control reports startup delay to the first observed display and the span between the first and last observed displays. Run it from the exported SDK with Blood 0.0.19.

```sh
blood run prism.presented --release | jq '.display_endpoints'
```

Copy only the revised `prism/presented.blood` into an SDK exported from [3ddcdc6](https://github.com/notakshayp/rakt/commit/3ddcdc60fab9ec6b2ad376737e2f5971dfe5611d) to reproduce the earlier behavior. The whole trial has a 4,000 µs startup delay, a 64,000 µs span and four intervals in both revisions. Skipping the outer attempts leaves three observed displays and two intervals. The earlier summary returned null for both endpoints. The revised summary reports a 20,000 µs first observed display delay and a 32,000 µs observed span. Adding a cut leaves that span and removes one interval. The trial and both budget verdicts remain false with skipped presentations. A route with only isolated presentations is still refused. These are supplied clock samples for [#67](https://github.com/notakshayp/rakt/issues/67).

The `gpu_evidence` control keeps the display and input clocks unchanged and sets one GPU duration to zero. With Blood 0.0.19, run this in the exported SDK.

```sh
blood run prism.presented --release | jq '.gpu_evidence | map_values({complete, target_30, stretch_60, missing_gpu, gpu_count: .gpu.count, intervals: .interval.count})'
```

Copy only the revised `prism/presented.blood` into an SDK exported from [27a3c49](https://github.com/notakshayp/rakt/commit/27a3c49ffd703affcb024bf8ba4f1d99a56ffe8a) to reproduce the older result. The previous report claimed four GPU measurements and passed both budgets with a zero duration. The revised report matches the absent-counter control exactly, keeps three measured GPU durations and three 16,000 µs display intervals, and leaves both budget verdicts false. The four-positive-duration control still passes. The fixture uses supplied timestamps for [#67](https://github.com/notakshayp/rakt/issues/67).

### Retain trial diagnostics after a marked restart

Run this control in the standalone SDK with Blood 0.0.19.

```sh
blood run prism.presented --release | jq '.trial_cuts | map_values(if type == "object" then {complete,target_30,stretch_60,intervals:.interval.count,peak_us:.interval.peak_us} else . end)'
```

Five display attempts follow simulation ticks 18, 19, 3, 4 and 5 after the simulated restart. The frame across the reset is 64,000 µs after its predecessor. With a cut there, the full trial keeps three within-segment intervals and the trial that discards one warmup attempt keeps two. Both peak at 16,000 µs and leave completion and both budgets false. The steady control keeps four intervals and passes. If warmup contains the whole cut, the two subsequent attempts give one steady interval and pass. Unmarked tick resets and repeated ticks still reject.

Copy only the revised `prism/presented.blood` into an SDK exported from [a100993](https://github.com/notakshayp/rakt/commit/a100993df311c15b6c0ba2ee6a14ca5a1259cc30) to see the previous result. The three restart summaries are null. The [Presentation clock](#presentation-clock) benchmark checks the controls with supplied timestamps for [#67](https://github.com/notakshayp/rakt/issues/67).

## Check stable surfaces

Run `blood run prism.surface_route` in the [standalone export](visibility.md) or `blood run rakt.bench` at the repository root. The [Prism fixture](../examples/consumer/prism/surface_route.blood) checks 55 adjacent pairs of the 64 × 48 fence sequence for [#67](https://github.com/notakshayp/rakt/issues/67). The clean run compares 141,281 eligible pixels with zero defects. For a minimal replay use frames 24 and 25, fast motion at rate 1 and 16-phase jitter. On frame 25 the fixture changes the surface ID, doubles depth and raises green at x = 54, 55 and 56 respectively on row 20. Expect 2,424 eligible pixels, one defect of each kind and first index 1,334. Coordinates and frame IDs start at zero.

Call [`rakt.temporal.check_surfaces`](../engine/surface_check.blood) with two adjacent clean frames and the candidate at the second pose and jitter. Split at skips. The control supplies motion and previous depth so a broken candidate cannot hide a hole. The nearest reprojected opaque sample must match the control ID and expected previous depth within 5%. Each eligible pixel counts once, testing ID or opacity first, then relative depth error (here 1%), then absolute error per linear RGB channel (0.1). A value exactly at the tolerance passes. Use a different ID or zero opacity with finite positive depth for missing coverage.

Treat `None` as insufficient evidence. Cuts, resizes, invalid buffers and zero stable samples cannot pass. These synthetic checks require matched controls and do not measure GPU speed, identify a wrong mip or detect repeated display frames.

## Check texture detail, held images and camera jitter

From the same standalone export run `blood run prism.route_faults --release`. The [moving fence](../examples/consumer/prism/route_faults.blood) uses 56 frames at 64 × 48 and the same 16-phase offset sequence. The test runs all 55 clean pairs before making three independent changes to frame 25. The `stable` array gives the number of eligible pixels per pair, starting with frames 0 and 1. Replay from `replay_from` through `frame` inclusive.

| Change at frame 25 | Expected result for frames 24–25 |
| --- | --- |
| Report atlas mip 3 where the footprint selected 2 | One wrong mip at pixel 1,334 |
| Copy every RGB channel from frame 24 while advancing the simulation | `repeated` is true |
| Resample a quarter pixel away from the scheduled horizontal offset | `jitter` is true at a 0.1 px tolerance |

Use [`check_route_pair`](../engine/route_check.blood) with two consecutive clean views and a candidate matching the second frame and tick. Supply camera pose, axial depth in metres, motion in pixels, offsets and optional presentation interval in microseconds. Record texture probes in increasing pixel order with the same asset, mesh tier, projected footprint and atlas level count. Levels are absolute, starting at zero. A fallback belongs in the clean control if intentional. With matching camera projections and sample positions, a missing resident level or a different sampled level counts as a fault on a stable, matching opaque surface. Read `expected_probe` and `actual_probe` to inspect the first mismatch.

The camera check reprojects stable control pixels through the measured pose and compares the maximum horizontal or vertical deviation to tolerance. Y increases upward. Exact RGB repetition counts when a stable control pixel changed and the current views use matching projections and sample positions. A static scene can remain identical. Use the surface check above for holes, depth and brightness. A skip, cut into the target frame, invalid data or no stable surfaces returns `None`. Mismatched probe positions or counts also return `None` when the views align. When the views use different projections or sample positions, independently valid probe lists may differ. Drift remains available. Held color and mip selection are unverified. See the [stationary phase control](replay-windows.md#check-a-stationary-sampling-phase).

The `ticks` controls change only simulation ticks and cut flags for the held-image pair. Frame IDs still advance from 24 to 25. Equal simulation ticks can be compared. A backwards tick makes the pair and replay window unavailable, regardless of whether the new view marks the cut. Before the #67 fix, ticks 26 → 25 without a cut still reported a held frame and a replay starting at frame 24. Resume comparisons with the next pair in the new segment.

This portable CPU fixture uses the atlas planner and synthetic frame metadata. Its mip probe represents a recorded sampling decision. It cannot verify hardware texture reads, clock accuracy, or repeats introduced by the display compositor.
