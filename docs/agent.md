# Connect your agent

Use the [world inspector](world-inspector.md) for provenance, live observations, writer transfer, disconnect and checkpoint rewind. Logical observers share a trusted host.

Use the [desktop editor tools](desktop-editor.md#use-the-agent-tools) to place grids, edit groups, inspect a 16,384-object document in pages, and change panel layouts.

Use the [scene workshop](workshop.md) to inspect, preview and apply edits with the same project API as the standalone editor. Session tools keep changes in memory. The local game controls save slots.

Build the project you trust first. The command and argument array below use absolute paths. Replace both occurrences of /path/to/rakt.

```json
{"mcpServers":{"rakt":{"command":"/path/to/rakt/rakt","args":["mcp","--project","/path/to/rakt"]}}}
```

On Windows use the full path of `rakt.exe` and double each backslash.

```json
{"mcpServers":{"rakt":{"command":"C:\\src\\rakt\\rakt.exe","args":["mcp","--project","C:\\src\\rakt"]}}}
```

The commands in this guide are for a POSIX shell. In PowerShell, write `.\rakt.exe` for `./rakt`. PowerShell has no `<` input redirection. Use `cmd` to pass a file to the executable.

```powershell
cmd /c '.\rakt.exe session --json < fixtures\investigate.jsonl'
```

The compiled scenes live in the executable. The server checks the project marker and snapshots two optional [timing reports](#query-a-recording-over-mcp). No project scripts are loaded. Each process owns one isolated simulation. IDs are process-local. EOF ends it. No sockets, accounts, model, external writes or capture permissions are required. Start a fresh server for a different build. Developer inspection and temporary mask and connection edits are available to the launching client. Never expose this development server to untrusted callers.

Use [MCP over stdio](https://modelcontextprotocol.io/specification/2026-07-28/basic/transports/stdio). UTF-8, one JSON-RPC message per line, at most 65,536 bytes, nesting capped at 32. Only tools are advertised. For 2026-07-28 pass protocolVersion, clientInfo and clientCapabilities in params._meta under io.modelcontextprotocol/ on every request. Start with server/discover. For [2025-11-25](https://modelcontextprotocol.io/specification/2025-11-25/basic/lifecycle) send initialize, wait for the answer, send notifications/initialized and call tools/list. No subscriptions, background jobs or unsolicited chat delivery. The QA package is an independent native client for the legacy flow. Modern discovery is unit tested. Inspector and third-party host configuration remain unverified.

1. Call project_describe with an empty object. The initial revision is zero.
2. Call session_start with `{"scene":"broken","expected_revision":0,"request_id":"start"}`. Read player_observe. Avoid developer tools for a completion run.
3. Save a sim_checkpoint. Hold right with input_send. Use sim_step for 38 ticks, input_release, then step two ticks. The player sees a closed door.
4. Use entity_inspect. The two boxes overlap, but the layer bit is missing from the mask. Restore the spawn checkpoint. Use scene_patch with mask 1, then repeat the player inputs. The temporary edit invalidates the old checkpoint. Use scene_undo at tick zero to reverse a patch.
5. Call replay_verify twice and session_stop. A matching replay of a broken game still reproduces the bug. Check the goal separately.

Each mutation takes the current expected_revision and a unique request_id of 1–64 UTF-8 bytes. Retry the immediately previous successful mutation with identical arguments to get the original result. Older IDs are rejected. Restart after 8192 writes. Each step accepts 1–600 ticks with a 3600 tick recording limit. No persistent edits. [Generated tool definitions](tools-v1.json) include input schemas.

For shell clients run `./rakt session --json < fixtures/investigate.jsonl`. Output is one object per line. [Recorded responses](evidence/investigation.jsonl) pair the actual MCP results with their inputs. Agent errors in a session are per-request. The CLI exits 0 for completion, 1 for a failed scenario or replay, 2 for invalid use and 3 for I/O failure.

## Check an optional extension

Read the `Extension lifecycle` record in `out/benchmarks/report.json` after the portable suite. The [separate host](extensions.md) also prints the same diagnostic payload as one JSON line with `blood run extension_host.main`. Inspect `counts`, `values`, `errors` and `released`. The expected failed upgrade preserves the first two values at 10, then the accepted revision advances the next value to 15. After shutdown expect `closed` true, `active` zero and one cleanup per successful initialization. The agent server never executes a supplied module.

## Inspect a slow frame

For per-job timings, upload bytes, object and asset searches, pose-matched comparisons and an editor timeline, see [frame attribution](frame-attribution.md). Use `frame_profile` with the recorded Prism route.

Use `./rakt trace FILE [FRAME]` with a [courtyard pacing report](platforms.md#courtyard-frame-pacing) on either CLI build. For [#54](https://github.com/notakshayp/rakt/issues/54) the query joins the raw columns before ranking. No window or running session is required.

```sh
./rakt trace docs/evidence/courtyard-paced.json
./rakt trace docs/evidence/courtyard-paced.json 794
./rakt trace docs/evidence/courtyard-sync.json 541
```

The first two commands should select the same row. Omitting the frame selects the first longest completion interval. Number frames from 1 after warmup. Frame 794 is lap 2, simulation tick 254. Frame 541 starts lap 2 at tick 1. Use the seed and tick with the original panorama route. The first interval begins at the last warmup completion.

| Recorded paced frame 794 | Microseconds |
| --- | ---: |
| Completion interval | 122698 |
| Between previous completion and frame start | 21 |
| Work from frame start through completion | 122677 |
| Preparation, including window polling and simulation | 112263 |
| Waiting for a drawable | 20 |
| Remaining work after drawable acquisition | 10394 |
| GPU execution, overlapping the timeline | 9007 |

Preparation, drawable wait and remaining work partition the work interval using the recorded integer microseconds. The remainder includes rounding. Do not add GPU time again. A zero GPU stamp becomes `null`. These are historical command completions. They cannot establish display cadence, input delay or which CPU job caused the stall.

The CLI accepts a regular file up to 1 MiB from the four-lap Metal probe with 120 warmup frames and 2,160 measured frames. A bad frame, uneven columns or impossible CPU durations return exit 2.

Other games can call [`rakt.timing.correlate`](../engine/timing.blood) with their own equal-length slices of completion intervals, work, preparation, drawable wait and GPU microseconds. Pass `.None` for the worst frame or `.Some(frame)` for a specific row. The [independent Prism test](../examples/consumer/prism/timing.blood) covers tied intervals and absent GPU timing.

### Query a recording over MCP

Call `trace_inspect` with `{"sample":{"profile":"paced"}}` to find the longest interval. Add `"frame":794` inside `sample` to request that row directly. For the same replay point with display sync, change the profile to `sync` and keep the frame number. These are two historical runs, so the longest interval can occur at a different tick in each.

The nested `trace` matches the CLI result. In a fresh process the outer `tick` and `revision` stay at zero while `trace.tick` is 254 for frame 794. The probe works before or during a session. It never steps the simulation. Try the same registry through the shell from the checkout root.

```sh
echo '{"name":"trace_inspect","arguments":{"sample":{"profile":"paced"}}}' | ./rakt session --json
./rakt trace docs/evidence/courtyard-paced.json 794
```

At startup MCP reads only the two fixed reports `docs/evidence/courtyard-{paced,sync}.json` for this tool under `--project`. The shell session uses the working directory. Each must be a regular file of at most 65,536 bytes. Restart to refresh. Missing or malformed data and a mismatched display sync flag return `trace_unavailable`. Unknown profiles, extra keys and frames outside 1–2,160 return `invalid_arguments`. Requests cannot supply a path.

## Inspect a crowd decision

Read **Crowd navigation** in the benchmark JSON. Compare `narrow.route` with `full.route`. The `alarm` rows identify actor slots, cells, sound levels, sight and chosen actions. Inspect `no_route`, `longest_wait`, `stuck` and `arrivals` for congestion or a missing crossing. See [the route and decision masks](navigation.md).

## Inspect physics replays

Run `blood run prism.physics_lab` in the [independent consumer](physics.md). Compare `routes[].bounds`, inspect the ordered impact events and debug bodies in `routes[].last`, and use `queries` for candidate counts and timings. No window is required.

## Test a frame budget

For [#67](https://github.com/notakshayp/rakt/issues/67), use `./rakt pace FILE HZ MAX_MISSES` with the same recorded courtyard probe as [trace](#inspect-a-slow-frame). The allowance is an inclusive count of late intervals. Set it explicitly for each route. The example uses the observed count to demonstrate the pass boundary.

```sh
./rakt pace docs/evidence/courtyard-paced.json 30 8
./rakt pace docs/evidence/courtyard-paced.json 30 7
./rakt trace docs/evidence/courtyard-paced.json 794
```

Expect exit 0 and then exit 1 for the two checks. Both report eight late intervals in 2,160 completions. The third command inspects the worst frame at lap 2, tick 254. The pacing report includes its immediate neighbours in recording order, starting at frame 793. The window can span a lap reset. The reported lap and tick always refer to the peak. Use exit 2 for invalid input or missing evidence and 3 for an output error.

| Stored completion intervals | p50 / p95 / p99 in µs | Peak in µs | Late at 30 Hz | Late at 60 Hz |
| --- | --- | ---: | ---: | ---: |
| [Game paced](evidence/courtyard-paced.json) | 16778 / 20775 / 28603 | 122698 | 8 | 1163 |
| [Sync on](evidence/courtyard-sync.json) | 32928 / 49421 / 63829 | 81569 | 873 | 2131 |

These historical timings include waits and pacing. They cannot measure input latency or displayed FPS. The tool counts each interval strictly longer than one period once, even if it spans several periods. At 30 Hz, 33,333 µs fits and 33,334 µs is late. The historical `over_33300` field uses a different threshold and counts 922 in the sync recording. The original reports are unchanged. Percentiles use nearest ranks.

For a different game, call [`rakt.timing.pacing`](../engine/pacing.blood) offline with a slice of positive microsecond intervals, integer Hz from 1 to 1,000,000 and an allowance from zero to the sample count. Separate discontinuous segments first. The function returns `.None` for missing or invalid evidence. It sorts a copy and returns one-based positions in the original sequence. See the [Prism regression](../examples/consumer/prism/pacing.blood) for a one-frame hitch that leaves p99 unchanged.

### Find clusters of late frames

Append a window length in frames to apply the allowance to **every** overlapping window. The original three arguments still check the whole route.

```sh
./rakt pace docs/evidence/courtyard-paced.json 30 2 30
./rakt pace docs/evidence/courtyard-paced.json 30 3 30
```

The first check fails (exit 1). Frames 765–794 contain three late completions at frames 784, 793 and 794. Allowing three passes (exit 0). Use those frame numbers with `./rakt trace` to inspect the work and waits. The sync recording has 30 misses in frames 965–994 at the same frequency.

Call `rakt.timing.rolling_pacing(intervals,hz,width,allowed)` on one continuous segment. The width must fit the recording and be positive. The allowance cannot exceed the width. The scan counts misses in linear time, retains the earliest full window with the highest count and lists its late frames in order. Both endpoints are one-based and inclusive. The CLI scans across lap boundaries because the completion clock continues. A frame window has no fixed duration.

## Audit a release

Find **Release bundles** in the report. `audit.graph.entries` records the root, parent edge, group and raw and compressed bytes for each stable ID. Compare `audit.partial` with `install.resume` and check `install.colors` for red, red, green, red, green across interruption, rejection, installation, rollback and restoration. See [the offline procedure](bundles.md).

## Inspect pose budgets

Compare the nine [pose budget trials](pose-budget.md) and four encodings of each clip. Read the joint and endpoint errors alongside contact drift, forced evaluations, missed markers and CPU skinning times.

## Inspect transparent effects

See the [Kiln comparison](transparency.md). Match the particle count before comparing projected footprints. Check the smoke leak control and thin-layer errors, then read the composition p95, modeled traffic and live target bytes.

## Inspect an asset edit

Use **Asset reload** in the benchmark JSON. Compare `edited` and `rejected` for identical revisions, compressed bytes and fingerprint. Compare `fixed` and `other` for changed compression and the same raw byte count. The [asset guide](assets.md) maps each changed bit to a record, including dependent material and model bindings.

## Inspect joint and cloth simulation

Run [the independent cloth lab](flex.md) for the two budget reports. Compare the impact and fallen poses, solver times, clipping and maximum motion, including the distant hold and return.

## Inspect a character pose

[Run the standalone courier](motion.md) to read selected clips, pose samples, contact ticks and crowd costs as JSON. The pose at tick 45 includes the physical jump height and the pose at tick 68 records the grip.

## Inspect input and focus

Run [Harbour Lights](inputs.md) with the scripted route to get the initial menu and one UI tree per action. Compare the final headings and focus with the five input routes in the shared report.

## Edit a look

Use [look graphs](looks.md) in `./rakt session --json` or MCP. Call `look_inspect` with `{}`. Supply a complete version-one graph as `graph` to `look_preview` for a private plan. `look_edit` also takes a fresh request ID and the expected session revision. In a live `bell` or `silent` scene, `look_capture` with `{}` applies the stored look to one surface image with fresh history. Use `frame_capture` for the game view. The standalone Prism workshop owns files and accepts the same graph.

## Check a game release

Inspect **Standalone release** and **Standalone Apple Silicon** in the benchmark report. Compare `north.pin` and `south.pin` before reviewing the replay and resource digests. Check `sdk_drift`, `asset_drift` and the `platforms` array. A compiled app without a graphical launch has no measured Metal result. See [the clean export](standalone.md).

## Inspect an independent scene

[Switchyard](entities.md) accepts one uppercase action per input byte in interactive mode. For a checked replay, run `./switchyard prism/switchyard.json RREEERRN` in the exported consumer. Inspect the JSON frames for sorted actors, local and world transforms, camera, tick and ordered lifecycle events.

## Tune an authored world

In the [packaged Ridge game](world-project.md), edit `ridge.json` and `clearing.json` in an isolated directory. Run `./ridge tune` and read `evidence.json`. Check `host`, `targets` and `comparison.outcomes` in order. Use `comparison.trials` for maximum image errors, the responsible pose and frame times. Keep `selection.json` with the two input files. Run `./ridge replay` in a new process to verify the 24 image hashes and restore the original detail setting.

For [Ridge on Metal](world-project.md#run-ridge-on-an-apple-m5), compare the shared route hash, target receipts and all four geometry totals. Read `Ridge-results/result.json` beside the signed app. Inspect `measured.gpu`, `measured.comparison.outcomes`, frame and command percentiles, missing time counts and both memory counters. Only a completed Apple M5 run can meet that named target.

## Inspect a streaming route

Read **World streaming** in the shared benchmark JSON. Compare `stream.last` with `control.last` for residency, chunk bytes, failure recovery and worker replies. Check `bad_pixels`, `missing` and the final `end` counters before comparing frame timings. The [standalone route](streaming.md) includes a reverse and a teleport with pending work.

## Inspect weather and tracks

Use the [rain path](runoff.md) to compare slow and fast digests, material gains, snow and ice depths, and the exact volume accumulated at each outlet. Inspect changes at ticks 13, 19, 31 and 117.

## Inspect the atmosphere

Read the [Tarn replay](atmosphere.md) in valley and shelter pairs. Compare visibility, wind, listener gains, shaft radiance and projected shadow direction. Verify the camera and weather cuts before comparing temporal stability.

## Inspect a multipass draw

Use the [standalone Quay export](metal-consumer.md#reproduce-quay) to run `blood run quay.preflight` without a display. The three intentional errors name assets 601–603 and their missing map or invalid transform. Columns in `panels` are shadow, mirror and camera draws for the cards alone. A zero camera count with a nonzero mirror or shadow count is expected in the last four poses.

Read `quay-results/scene.json` after the desktop test or the **Quay multipass on Metal** entry in the shared report. Match the blocking and queued rows by array position. For each queued row the corresponding `gpu_us` array entry belongs to the same frame. The four `encode_ns` values measure CPU work in shadow, mirror, camera and resolve order. The first two queued draws allocate the two target sets. Later poses replace geometry and material bindings with those sets still resident.

## Inspect mesh detail

Call `detail_inspect` with `{"sample":{"pose":0,"instance":5400}}`. It replays the [10,000-sphere benchmark](detail.md) from its initial camera through the requested pose so the result includes the same history as the benchmark. It leaves any running session untouched. The pose range is 0–299 and the instance range is 0–9999.

| Pose | Instance 5400 | Asset index | Hidden | Coarse | Medium | Fine |
| --- | --- | --- | --- | --- | --- | --- |
| 0 | Fine, 252.95 px | 2 | 5582 | 3362 | 1024 | 32 |
| 299 | Hidden | null | 9645 | 61 | 244 | 50 |

The object is still in the field at pose 299. Its sphere is outside the current frustum. A visible tier with a missing mesh instead points to the consumer's asset selection or submission. The tool reports the fixed benchmark only. For another game, expose its own per-camera `DetailCounts` and history from `select_detail`.

For [Mossfall](mossfall.md#continuous-replay-and-paired-controls), run `blood run prism.mossfall_inspect --release -- 825 lit` in the standalone export. Read `state` for collision and lamp state, `inventory` for the selected courier tier and `decisions` for triangle counts in the light, reflection and camera passes. The `png_base64` image is the 1280 × 720 CPU reference. At the same tick, use `color`, `depth`, `normals`, `material`, `owners`, `shadow` or `lod` to inspect an individual 320 × 180 geometry map.

For a tree behind a masked occluder, use [Prism's standalone query](visibility.md#masked-ridge-views). Run `blood run prism.ridge_inspect -- 0 0 8` in the exported consumer. Tree 8 is occluded in the camera but remains exposed when the second argument selects the light (2).

## Investigate the 3D gate

Run `./rakt session --json < fixtures/lookout.jsonl` or build the separate QA client and run `./out/client bell`. The CLI stream includes media as base64. The [38-call transcript](evidence/lookout.jsonl) replaces each payload with the name of the field that matched across transports.

At any tick in `bell` or `silent`, call `pass_capture` with `{"pass":"ids"}`, `{"pass":"depth"}`, `{"pass":"albedo"}`, `{"pass":"normals"}` or `{"pass":"shadow"}`. These read-only CPU views are 320 × 180, even when the window is in high detail. Gold (#ffc34c) identifies the bell assembly (3) and pink (#e84468) the gate (4). Depth fades from warm to cool with distance. Use `scene_pick` for a number in millimetres. Albedo shows the base mesh colors before weather and glow. Normals map the visible triangle’s world X, Y and Z to RGB, facing the eye. Green indicates an upward-facing floor. Shadow measures visibility from the sun camera. White is exposed, black is occluded or background. Pair the latter with IDs to exclude sky. These are reference passes. They do not read the Mac drawable or switch the backend. Replay export takes one pass per call, without `--hd` or `--film`.

For a focused still, send the same pixel to `photo_capture`, for example `{"pixel":{"x":124,"y":65}}`. The input is a coordinate in the original 320 × 180 frame. The output is a newly framed 640 × 360 PNG. It takes 12 CPU renders and leaves the revision and tick unchanged. Call it between steps. The equivalent replay command is `./rakt photo fixtures/bell.rkt 0 124 65`. Append `--hd` for 48 samples at 1280 × 720 or `--pinhole` for the single-sample control.

1. Start `silent`, take a frame and call `scene_pick` with `{"pixel":{"x":124,"y":65}}`. The bell surface is 4777 mm along the camera axis at spawn. The top-left PNG origin is (0, 0). The visible mesh wins before rain and glow. IDs name surface groups, not unique instances.
2. Checkpoint, walk 74 ticks and press start for one tick. `audio_inspect` reports an active bell 179 cm away. Move forward another 166 ticks. The gate is still locked at 760 cm. `entity_inspect` exposes the disconnected listener.
3. Restore spawn and use `bell_link` with `{"connected":true,"expected_revision":11,"request_id":"repair"}`. This session-only edit resets the tape and invalidates the checkpoint. Use `scene_undo` at tick zero to undo the latest edit.
4. Repeat the same input. `events_read` now reports the strike at 75, open gate at 111 and shelter at 241. Gain falls from 1000 to 150 parts per thousand. Compare the captured PCM and verify twice. The longer gallery tape looks around first, so its event ticks differ.

## Watch the MCP session

Pass `--visible` after the project path to open the same host’s native window on macOS or Windows. The `rakt.headless` build has no window. Issue session_start, then hold and step. Use frame_capture for the game-only PNG at the reported tick. MCP returns an image block and a metadata object. The JSON session returns png_base64. The window adds an ownership strip. T takes human control, clears held actions and pauses. P resumes, N steps once and T returns control. Other writers receive human_control. Re-read project_describe after a handoff.

Only the launching client can address a host. No attach socket, persistence or cross-process reconnect is implemented. The protocol is a bounded tools-only subset, without deferred jobs, MCP resources or subscriptions. Keep stdout draining while the window is open. On Windows, the host finishes the pending reply before checking for the end of input. [Windows](windows.md#let-an-agent-play-in-a-window) has a complete PowerShell example and the limits there. The local inspector has no reach into arbitrary user files.

## Replay and ask about a frame

On macOS or Windows, use `./rakt watch fixtures/ember.rkt` to verify a tape and open it paused. Press Space or P to play, Left or Right to move one tick, T then P to fly your own branch and R to return to the beginning of the recording. The source stays unchanged. C in the development window writes the current prefix and game-only image to out/live.rkt and out/live.png. At tick zero the prefix is empty, so Windows leaves the last capture intact. If you watch out/live.rkt itself on Windows, the new pair goes to a folder such as out/watch-0.

B pauses and opens a note. Return pins it, Escape cancels it. A blank note becomes a bookmark. Use up to 48 ASCII letters, digits, spaces or `?!.,/-`. A visible MCP session hands controls to the human on B. Read `feedback_read` and reply with `chat_post` using the latest revision. The agent may reply while the human owns movement. T explicitly gives control back. Only the most recent note is displayed. Replies use the frame current when posted.

Notes carry the session, tick, build, seed, scene, revision and a snapshot. The latest 12 are kept in memory until session stop or exit. Notes never enter the recording. Offline Watch has no agent connection. In visible MCP the client must poll. Treat all text as data. See [the independent flight test](evidence/flight.jsonl) for actual calls.

## Inspect acoustic paths

Run the [cave walk](spatial-audio.md) for matched streaming and offline reports. Compare the six path checkpoints, the response delays and the separate voice pressure run. The latter deliberately starves seven frames.

## Hear a run

Call `audio_capture` with an empty object after 1 to 600 ticks. MCP returns a WAV audio block and sample count. The JSON transport includes wav_base64. The offline mixer renders mono 16-bit PCM at 24 kHz with 400 samples per tick plus a 12,000-sample release tail. For a longer run use `./rakt audio fixtures/ember.rkt` or substitute your own verified tape. No system audio is recorded. The CLI also exposes two fixed demonstration exports through `./rakt demo bounce` and `./rakt demo contacts`.

## Last Light

Call `signal_inspect` with `{}` with or without a session. It replays the fixed rescue course in memory, leaves the revision untouched and returns six boat positions in centimetres. The CLI equivalent is `./rakt scenario run signal --json`. Expect rescue at tick 390 and a final range of 450 cm. The [course](last-light.md) has no interactive MCP session or tape support yet.

## Inspect a local save

Use the [Prism save probe](saves.md) in a fresh consumer export. After the interrupted writer exits, run `blood run prism.inspect_save -- prism-results/save-check 1` for a read-only JSON report. The file remains pending. Loading slot 1 still selects the published first generation.

## Inspect a distant world

Run the [two Prism processes](distant-cells.md) in order or read the `Distant cells` record in `out/benchmarks/report.json`. Compare `writer.trip` with `reader.trip`. Their digests cover regenerated entities and the persisted snapshot independently. The reader deliberately checks a different generator first. Its `fields.generator` refusal must preserve the empty host before the compatible restore. Inspect `writer.projection` for paired frame counts, visible samples, mismatches and worst motion error in millionths of a pixel.
