# Benchmarks and checks

[Mac results](evidence/benchmarks.md) · [Machine-readable results](evidence/benchmarks.json) · [Latest CI runs](https://github.com/notakshayp/rakt/actions/workflows/check.yml) · [Play Alpine Pass](#play-the-standalone-example)

## Which run should I check?

| Goal | Where to look or what to run |
| --- | --- |
| Review a pull request | Open the **Blood** workflow for the revision and read the Linux and macOS job summaries. Each one lists passes, failures and skips. Check the packaging step separately. |
| Check a commit locally | Run `blood run rakt.bench` from the repository root. This is the same portable suite as CI. |
| Compare visuals, GPU cost or pacing | Run `blood run rakt.bench -- --metal` in an Apple Silicon Mac desktop session. It includes the portable suite. |
| Repeat Depot startup | Run `blood run rakt.bench -- --depot` on an Apple Silicon desktop for [20 alternating launches](bundles.md#repeating-the-depot-startup-trial) and the release checks alone. The repeated Mac measurements are pending. |
| Inspect a single item | Open the [JSON report](evidence/benchmarks.json) and find its name in `checks`. Follow the guides below for individual debugging commands. |

Use Git and [Blood 0.0.19](https://github.com/anomalyco/blood/releases/tag/v0.0.19) on Linux x86-64 or macOS arm64. Keep the compiler's support files beside it and put its directory on `PATH`. On macOS install the command line developer tools. Only one checkout is needed. The [runner](../bench/checks.blood) exports the current commit into a fresh directory under `out/benchmarks`. It never looks up other contributors' worktrees. Run from a clean checkout so the runner itself matches the commit. Uncommitted game and engine edits are excluded.

The latest report is `out/benchmarks/report.md` with data in `out/benchmarks/report.json`. Use the printed `out/benchmarks/<commit>-<run>/` directory to compare two runs. It retains both reports, the Mac app when built, and the Alpine image pairs after a hardware run. Successful runs discard their temporary source and build tree. Failed runs retain it for debugging. The runner returns 0 on success, 1 for failed checks, 2 for usage or setup errors and 3 for file or report errors.

Hardware checks are **skipped** in portable mode. An explicit Metal request fails if Metal is unavailable. In a restricted terminal that cannot launch apps, use `blood run rakt.bench -- --desktop` and open each local bundle as its path appears. This runs the same measurements and waits up to five minutes per launch. Keep the machine awake, do one hardware run at a time and avoid competing workloads. The normal `--metal` path opens and closes the apps automatically.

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
| [Prism visibility](visibility.md) | Compare the camera, two reflected views and a light using the same five boxes in the standalone SDK. The report includes each ordered ID list. |
| [Spillway and immersion](spillway.md) | Trace a marker through five reaches and two lake levels, count immersion and shoreline events, verify mirror IDs, and time CPU samples and 55 cross sections. |
| [Headless bank survey](survey.md) | Compare 4,608 seeded poses with a clean generator. Require seven distinct findings, exact four-input replays twice each and a passing reflection probe from a separate process. Report elapsed ns. |
| [Bank rule replacement](survey.md) | Compare two asset sets at the same Bank pose. Clearing rule 701 and introducing rule 702 must both appear in the change report. Replay rule 702 twice with the exact four-input suffix. |
| [Mesh pages](mesh-pages.md) | Fly 128 matched software-rendered frames from the valley to two scanned boulders. Check coverage through delayed reads and teleports. Record resident payloads, process RSS, per-asset evictions, CPU page service stalls, silhouette distance, depth error and p95. |
| [Resident chunks](visibility.md#resident-chunks) | Rebuild 270 moving view lists with zero geometry uploads and replace 528 bytes. On Metal, match 40 pairs of ID and depth images against full draws. The camera-only control must lose content in both reflections and the light. |
| [Render graph](render-graph.md) | Compile capability profiles and run three ordered draws through split and fused CPU schedules. Check linear RGB within one code value per channel, timestamps, traffic and live storage. With `--metal`, require an Apple GPU memoryless depth texture and device timestamps. |
| [Four-view presentation](visibility.md#four-view-presentation) | Check 96 ID and depth pairs and three 900-frame Metal runs at 720p. Require two 528-byte replacements, matching independent draws and measured display intervals. |
| [Gate crash window](crash-window.md) | Keep the newest 120 inputs after 3,601 ticks and replay from checkpoint 3,481 in a separate process. Verify position and the gate event, reject a truncated file and check that a failed destination leaves the capture readable. |
| [Gate crash recovery](crash-window.md#preserve-a-checkpoint-across-an-interrupted-write) | Publish a Gate window, then exit a separate writer before publication. Replay the committed generation after the writer exits and after a refused publication. Publish the new one, truncate it in the test store and verify fallback through replay. |
| [Gate timeout capture](crash-window.md#capture-a-gate-goal-timeout) | Miss the open-gate goal after 140 idle ticks. Opt-in capture preserves exit 1 and the diagnostic, replays 120 inputs from checkpoint 20 in a new process, and reports a refused write separately. Success and malformed fixtures produce no capture. |
| [Mossfall](mossfall.md) | Replay 1,080 ticks twice and compare seven debug views at six poses. On Metal, check the same gameplay digest, visibility, interaction and 1,049 post-warmup display intervals. The portable display control injects a hitch and a missing timestamp. |
| [Scene plan and Prism scene](metal-consumer.md#render-a-scene-with-shadows-and-a-reflection) | Verify per-view selection and reject a budget one byte too small. On Metal, require nine byte-exact comparisons, three live presentations and unchanged geometry uploads across a resize. Record CPU encoding in ns and whole-command GPU duration in µs when available. |
| [Pose budgets](pose-budget.md) | Compare four clip encodings, the 1, 32 and 256 rig stair runs at three rates and an isolated vertex skinning probe with `--metal`. |
| [Tarn atmosphere](atmosphere.md) | Compare dawn through night, shelter, fog range, wind, solar shadow, reflected sky, history rejection and packed volume layers. Add matched Metal draws with `--metal`. |
| [Quay lighting](quay-lighting.md) | Compare nine software targets against full geometry, measure nearby lamp response and ridge isolation, move a blocker, track a post in two mirrors and report pass timings and live target bytes. |
| [Room lighting](indirect.md) | Compare 4 and 64 samples against 1,024 across a thin wall. Check emissive panel moves, a geometry edit and cave teleport. On Metal compare six device results with the CPU at the same budgets. |
| [Cloth and articulation](flex.md) | Repeat a partial-body impact, recover a free root and pull a cape through a doorway. Compare solver budgets, contact, angular limits, pinning, stretch and clipping. |
| [Courier animation](motion.md) | At 1, 32 and 256 rigs, verify eleven markers, a physics landing, hand contact and sub-millimetre placement limits across a turn, uphill sprint, jump and reach. Record CPU cost in ns. |
| [Action map and UI](inputs.md) | Run the Harbour Lights puzzle through four synthetic device routes and headless actions. Verify releases, focus, 200% German text, feedback requests and CPU frame time. |
| [Scene workshop](workshop.md) | Build from blank, inspect and edit a prefab, undo and redo, reject stale edits and reopen 24 frames in a second process. Compare entity states and plan images and record edit time. |
| [World inspector](world-inspector.md) | Trace an offscreen object to a prefab, change its transform, reload a checkpoint and repeat. Verify two pairs of images, cell, material, body, motion, per-view pixels, edit time and input release. |
| [Scene entities](entities.md) | Replay Switchyard with two prefabs, a moving character, a linked switch, camera follow and a level transition. Compare nine active and six blocked snapshots including event order, entity counts and replay time. |
| [Peer replay](netplay.md) | Drive two prediction clients for 200 headless ticks with variable delay, loss, a late join and a reconnect. Check packet caps, immediate input, interest, corrections and exact convergence to local replay. |
| [Quay](metal-consumer.md#queue-a-multipass-scene) | Check asset IDs, map requirements and isolated shadow and mirror selections. Recheck eight recorded Metal triplets and four saved controls offline. On Metal, compare fresh blocking and queued drawable pairs to unculled captures with two target sizes. Verify five material controls, queue limits, replacement, resize and shutdown. |
| [Prism display queue](metal-consumer.md#measure-the-live-frame-queue) | Four matched 30-second runs at 720p with Metal. Check presentation and input timing, queue depth, replacement counts, 24 image triplets and shutdown. |
| [M5 sustained presentation](sustained.md) | Use `--sustain` or `--sustain-desktop` alone for one first-process pass, two reversed 720p pairs and a five-minute queued traversal. Require power, focus, display and GPU evidence, matching collision routes and 12 matching image triplets. |
| [Ridge occlusion](visibility.md#occlusion-after-the-opaque-pass) | Match full depth, IDs and color for 24 CPU poses. Record selection and draw totals in ns for 12 blocked and 12 open views. With Metal, compare all 48 pairs of ID and depth images and time the ID draws in µs. |
| [Tunnel restart](tunnels.md) | Carve, fill and reopen a tile seam. Require ten exact image pairs, bidirectional collision checks, nine invalidated queries, a clean restart and update times. |
| [Crowd navigation](navigation.md) | Close a market door, unload a crossing and move the goal. Check both visibility runs for identical events, 24 arrivals, bounded searches, waiting and CPU time. |
| [Masked ridge views and inspection](visibility.md#masked-ridge-views) | Match all 72 camera, mirror and light views, retain every stale query and explain one tree across a cut. With Metal, compare 144 pairs of ID and depth images and record 24 live full and selected draws through completion, including selection and index updates. |
| [Bounded tile preparation](jobs.md) | Compare one and three native workers. Test late scene and buffer retirement, cancellation, dependencies and failure, then verify staging lifetimes and record owner wait in ns. |
| [Ridge geometry and hardware](world-project.md#run-ridge-on-an-apple-m5) | Match all 96 indexed submissions to the terrain stream. On Apple M5, launch the signed release at 1920 × 1080, compare 24 device poses at four levels over two laps, verify the restored setting, images and steering, and check frame ns, GPU µs and memory against the named target. |
| [World project](world-project.md) | Launch a packaged 64 km² game, tune four levels at 24 CPU poses over two laps, verify six matched captures and replay the retained setting in a fresh process. Report per-level pixel errors, p50/p95/p99 in ns, peak RSS, host and resolution. Check each hardware target separately. |
| [World streaming](streaming.md) | Compare two sources and eight detail slots with a 192-cell resident control. Check collision, rendered IDs, failures, cancellation and release. Record proxy draws, peak bytes, cold load and p95/p99 CPU frame time. |
| [Instance sweep](instances.md) | Sweep 1, 1,000 and 100,000 indexed instances across camera, reflection and light. Verify stable IDs, incremental ranges, overflow, packed uploads and 36 CPU raster frames per size. With `--metal`, audit GPU-selected IDs and compare direct vs indirect images, frame p95 and device times. |
| Engine and SDK | Blood check and tests in the root and stand-alone consumer workspace, platform build and source policy. Mac also builds Prism and Alpine. |
| [Spatial mixer](spatial-audio.md) | Compare streamed and offline stereo, measure wall and room arrivals and check event timing, voice priority, underruns and buffer cost. |
| [Kiln transparency](transparency.md) | Track coverage, overdraw, weighted blend error and half-size smoke near a moving depth edge. Add Metal p95 and resource allocations with `--metal`. |
| [Slab response](surfaces.md) | Wet one slab, compare filtered PBR samples, sliding and impact filter gains with its dry twin, then reload in a separate process. |
| [Asset reload](assets.md) | Draw a skinned glTF banner, replace its texture, lose a binary reference and recover. Check dependent revisions, PCM and mip data, cooked fingerprints, resident bytes and reload latency. |
| [Release bundles](bundles.md) | Compare two clean builds and a three-chunk offline patch. Interrupt and resume across processes, roll back and measure the first playable bytes, installation size, RSS and input latency. Add four actual readbacks with `--metal`. |
| [3D physics](physics.md) | Replay 638 impacts, a swinging chain, stairs, slope and a moving platform at three fixed render rates and one jittered rate. Bound drift and penetration, check 12,800 rays, settle crowds of 64, 1,000 and 5,000 spheres and report nanoseconds. |
| [Machine budgets](machine-budgets.md) | Drive four modelled machines for five minutes with heat and changing scenes. Require p95 within each frame rate, under 1% late frames, at most one change taken back, memory within the class, a richer picture on the faster machine and the same game state on all. Report late frames against a fixed choice. |
| [Picture systems on every core](frame-crew.md#share-the-picture-systems) | Run bounced light, fog, contact shadows, reflections and upscaling on one core and on 1, 2, 4 and 8 requested workers. Require the same light to the bit and zero allocations on one core. Report p50 and p95 in ns. |
| [Frame crew](frame-crew.md) | Run the same 90 frames with 1, 2, 4 and 8 requested workers, with and without overlapping simulation and rendering. Require identical simulation and image hashes and report frame, idle and input times in ns. |
| [Shader languages](shared-shaders.md) | Write each calculation of the engine once for Metal, GLSL and HLSL. On a Mac require the Metal compiler to accept every one, elsewhere `glslangValidator` for the other two. Skipped without them. |
| [Shared calculations on Vulkan, software device and graphics card](shared-shaders.md#check-it) | One row for each kind of device, and the kind that is missing is skipped. Run contact shadows and their smoothing on a Vulkan device for three views of 57,600 pixels. Require a mean difference below 0.0001 from the CPU and at most 10 pixels that differ by more than 0.01. Fill 110,592 fog boxes for six frames that remember each other. Require less than 0.05% difference in light, and that a wrong number in the call is noticed. Repeat it in clear air and in three kinds of very thin fog, with only finite numbers. Allow 2 calls and 32 MiB a frame. Let bounced light collect for 40 frames in a house whose door opens and in a tunnel with a moving car. Require less than 0.05% difference from the CPU, and that a sky wrong by a tenth is noticed. Allow 24 calls and 16 MiB a frame. Follow reflections for eight frames with a moving eye. Require less than 0.5% difference, at most 20 pixels where a ray met another thing, and that a probe in the wrong place is noticed. Allow 3 calls and 16 MiB a frame. Bend 1, 32 and 256 talking heads with 21,441 vertices each. Require every vertex within a thousandth of a millimetre of the CPU, and that missing expressions are noticed. Allow 4, 40 and 280 MiB. Build 57,600 pixels from 14,400 and 25,560 for 24 frames, with a change of scale, a cut and a frame that gets lost, and two frames of 2560 × 1664. Compare every pixel of every frame with the CPU, the kept past included. Require finite numbers, less than 0.05% difference in light, at most 20 pixels that differ by more than 0.02, and that a missing motion is noticed. Allow 1 call, and 8 or 512 MiB. Light 230,400 pixels with 1, 32 and 256 lamps and a low sun, and a later view with 256. Require less than 0.05% difference in light, at most 100 pixels that differ by more than a tenth, and that a wrong shadow tile is noticed. Allow 1 call and 48 MiB. Lay 10,000 marks on every pixel of three looks. Require a mean difference below 0.0001 in color, roughness and direction, at most 20 pixels that differ by more than 0.02 or show another number of marks, and that marks which are a tenth too wide are noticed. Give 32 marked points again with owners and at places that no decal can have, and require those 288 back unchanged. Of two surfaces at the same place, only the one that accepts a seventeenth mark can report an omitted mark. Allow 1 call and 40 MiB. |
| [Sound on Linux](linux-vulkan.md#sound) | Mix, limit and convert two seconds of sound and send it to an ALSA device that writes a file. Require every number unchanged and the right tone. Skipped without the ALSA headers. |
| [Vulkan on Linux, software device and graphics card](linux-vulkan.md) | One row for each kind of device, and the kind that is missing is skipped. No message of the validation layer may appear on either stream, and a leak on purpose must be heard. Draw the town of 100,000 things with Vulkan and compare every pixel with the CPU. Show it in a window at three sizes, send keys and mouse, start again after giving up the device, and let the device choose what to draw. Require a clean validation layer. Skipped without Vulkan 1.3 and its tools. Software times are labelled. |
| [Upscaling](upscaling.md) | Build full pictures from frames with 100%, 56%, 44% and 25% of the pixels, with thin rails, a sign, a rolling ball and sparks. Compare with 64 samples a pixel and with stretching. Require less flicker, no trails and no new memory when the size changes. Drive the scale with modelled frame times at 30 and 60 Hz. |
| [One draw list](draw-list.md) | Look at a town of 1,000 and 100,000 things from a street and a hill. Turn off each saving alone. Require the same picture every time, and a reason for each thing that agrees with it. Report draws, triangles, memory and time in ns. |
| [Draw-list frustum on Vulkan](draw-list.md#device-frustum-candidates) | Test actual street and hill bounds at 1,000 and 100,000 slots, plus a near and far plane control. Compare every candidate with the CPU draw list, verify removed slots, and report one dispatch, bytes and device time. A separate soft edge keeps one conservative extra. Keep software Vulkan and graphics-card evidence separate. |
| [Moving draw list](draw-list.md#move-things) | Move 5,000 of 100,000 things in every frame and swap up to 100 on 1, 2, 4 and 8 requested workers. Require the same lists on each, 0 wrong pixels in eight pictures, a hidden test that rests only from the hill, and mixed meshes that at least halve the largest jump. Report the time to change and to choose in ns. |
| [Talking faces](talking-faces.md) | Let a character speak, look aside, blink and smile. Move 1, 32 and 256 faces of 21,441 vertices with bones and shapes. Compare positions with the plain way. Require closed eyes and lips, and the right place of each vertex a frame ago. Report memory and time in ns. |
| [Close-up characters](close-ups.md) | Look at an original character in sunlight, by a lamp and against the light, then shake the head. Compare skin with exact sums on balls and bars. Require hair that keeps its length, stays outside the body and has still edges. Report the cost at three distances in ns. |
| [Contact shadows and reflections](contact-and-reflections.md) | Move a post past a rough metal ball, then turn the view away. Compare contact shadows and reflections with exact rays. Require a smaller error than without them, and no old image that drags behind. Report memory and the time of each step in ns. |
| [Bounced light](bounced-light.md) | Open a door to the sun, let dusk fall and drive a car through a tunnel. Compare the probes with random paths. Require little light behind a closed thin wall, updates only where something changed, and a still picture at rest. Report memory and update time in ns. |
| [Decals](decals.md) | Put 10,000 marks on a wall, a floor, a turning drum and a bending figure. Compare with asking every decal. Require marks that stay in place, nothing on excluded or hidden surfaces, a stretch limit, and the same result after storing half of the wall. Report memory and time in ns. |
| [Fog and clouds](fog-and-clouds.md) | Move a lamp through a foggy room, switch it off and open a door to the sun. Then look at clouds from below, inside and above. Compare both with fine steps. Require no light in a closed room, little left after the lamp goes out, and the cloud cover that was asked for. Report fill and ray time in ns. |
| [Many lamps and shadows](lamps.md) | Walk past 1, 32 and 256 lamps under a low sun while a cart moves. Compare short lists with every lamp and shadows with rays. Require steady sun shadows, no light through roofs, exact reach and a fixed drawing budget. Report sorting and shadow time in ns. |
| [Visual level editor](level-editor.md) | Build a level from nothing with a pointer and keys, undo and redo all of it, save, reopen, play and pause. Require the same level and frames as typed operations. Report time from input to change in ns, and drawing time. |
| [Live sound path](live-sound.md) | Walk from a meadow into a cave while the music changes, a guide speaks and the sound device is replaced. Require no gap, exact event samples and the same result twice. Report delay, mixing time and callback time in ns, also with real threads. |
| [Menus in four languages](menus.md) | Complete a menu in English, German, Arabic and Hindi at 100 and 200 percent with keys and an input method. Require every letter, visible focus, contrast and one batch, and draw a sign in the world. Report frame time in ns and memory. |
| [Compressed assets](compression.md) | Cook color, normal, roughness and cut-out maps to ASTC and BC, slim three models and shrink streaming pages. Compare disk and memory bytes, image error, angles, positions and load time with the plain assets. Report CPU read time in ns. |
| [Multiplayer room](multiplayer.md) | Let 2 and 16 players share a physical room over a network that loses, delays, repeats and damages packets, with one player reconnecting. Require the exact host state at the end and shots that match what players saw. Repeat over real sockets. Report corrections, bytes, delay and host time in ns. |
| [Digging ground](earth.md) | Dig a crater and a tunnel through a ridge, save, reload and walk through. Require no gap at any detail level, matching contact, fallen crates, a new path and the same ground after loading. Report bytes and stroke time in ns. |
| [Cutscene timeline](sequence.md) | Play a 20 second scene from data, then seek, resume, skip and film it. Require the same state, frames and event order as straight playback, with every event once. Report evaluation time in ns. |
| [Pouring liquid](liquid.md) | Break a dam around a crate, pour a jug into a basin and send a waterfall from one lake to another. Require exact water totals, no drops inside solids and the expected float height and level. Report drops, squeeze, memory and time in ns. |
| [Cloth, ropes and soft bodies](soft.md) | Fold a cape on the floor, swing a crate on a rope and pull a soft block through a narrower door. Require no cloth passing through itself, bounded stretch and volume error, correct pulls and an exact repeat. Report time for each in ns. |
| [Exposure and motion blur](camera.md) | Walk from a cave into sunlight, then pan past a railing with a lamp in hand. Compare the blur with film sampled at 64 moments a frame, and exposure at 15 and 60 Hz. Report errors, changes of direction and CPU time in ns. |
| [Shoulder camera](camera.md#keep-the-camera-clear-of-walls) | Drive the same five-minute shoulder route twice at 60 simulation ticks per second. Compare a centre ray and a swept lens against the wall bounds. Require 4,560 clipped ray poses, zero clipped boom poses, 60 recoveries and no outward step above 80 mm. Report route time in ns. |
| [Open ocean](ocean.md) | Raise wind waves, sail through them, turn across the boat's own wake and run up a beach. Compare wave height with its spectrum, look for tile seams and require the same trip at 30 and 144 Hz. Report wave, ripple and query time in ns and memory. |
| [Breaking objects](shatter.md) | Cut a wall and an arch into sealed convex pieces, hit the wall twice and knock the legs from under the arch. Require exact volume and mass, repeatable pieces and an identical end after a restore. Report freed pieces and physics tick time in ns. |
| [Disk streaming](residency.md) | Fly and jump past 27 MB of assets with 1.5 MB of CPU and 1 MB of GPU space, slow and failed reads and one damaged asset. Require both budgets in every tick, correct bytes and an exact replay. Report missing detail, bytes read and game thread time in ns. |
| [Layered navigation](routes.md) | Send 200 people of three sizes over a bridge, under it and through a door that closes. Require every arrival, no wall contact and bounded overlaps. Report replans, rebuilt tiles and CPU time in ns. |
| [Vehicles](vehicles.md) | Lap a car over dry stone, wet stone and ice, cross a wake by boat, and take off and land a plane in a crosswind. Require one identical end state at 30, 60 and 144 Hz and report the cost of each vehicle in ns. |
| [Smoke and fire](smoke.md) | Fill a room that has a door while a paddle turns, then seal the door. Require balanced grams, no smoke through a wall one face thick, a flame and better mixing with the paddle. Report leftover flow, cells, memory and step time in ns. |
| [Mapped glTF surface](models.md#sample-an-imported-material) | Cook five map slots into three shared PNG mip chains and sample a skinned banner on the CPU. Check channel factors, mirrored normals, missing resources, dark emission and resident bytes. |
| [Model import](models.md) | Load four models, including a Blender export, from JSON and GLB. Compare 34 poses and nine pictures with three.js, and load 1,600 damaged files. Report the largest position difference, pixels that differ and import times in ns. |
| [CPU buffers](../bench/portable.blood) | Seed 213 changes the color, depth or object count or the height in 64 trials. Reject draws, halos and PNG capture before changing a plane or collecting vertices. Restore the same view and require a triangle at the center with RGB 12, ID 7, reciprocal depth 1, 60 vertex bytes and a nonempty PNG. |
| [Hot paths](hot-paths.md) | Run contacts, animation, skinning, particles, culling, mixing, bounced light, fog, contact shadows and upscaling for 240 warm frames each. Require zero heap allocations and report p50, p95 and p99 in ns. |
| [Reviewed baselines](hot-paths.md#catch-a-regression) | Compare 49 machine-independent counters, including draws, triangles, uploads and allocations, with reviewed ceilings. A separate CI step compares speed with the base revision on one machine. |
| [Rigid shapes](physics.md#boxes-capsules-hulls-and-terrain) | Tumble 60 crates, capsules and wedges down triangle terrain past a stack of ten crates. Match three render rates and bound stack drift, overlap and terrain clearance. Report step time in ns. |
| [Joints and motors](physics.md#hinges-sliders-motors-and-breakable-joints) | Swing a crane load into a stack, push a crate with a powered door and overload a chain. Match three render rates and a saved world, and bound anchor error, hinge overshoot and energy. |
| Games, physics and audio | [Last Light](last-light.md) must match the six poses and rescue at tick 390. Gate, Ember, Bell and Panorama replay recorded ticks. The suite also exercises contacts, bounce, audio and the intentionally broken bell. |
| Camera and renderer | Five inspection passes, reference PNGs, a focus error, distinct pinhole and lens shots, and Watch and Takeover captures. |
| Agent | The MCP project probe tests the former 4 KiB boundary, the 64 KiB limit and a wrong package name. The independent [wire client](../qa/client.blood) compares three CLI and MCP transcripts. It checks the Last Light route and [inspects a disappearing instance](agent.md#inspect-mesh-detail) without starting a game. |
| [Mesh detail](detail.md) | A 300-pose warmup and four measured laps over 10,000 bounds. Timing in ns covers one entire selection call. All 12 million classifications must be accounted for with zero selection allocations. History setup is separate. The approach and retreat must match the published sweep. |
| [Vegetation](vegetation.md) | Walk from grass to the summit and reverse tile arrivals. Verify 32 placement hashes, 27 paired CPU poses, ground contacts, hand placements, collisions, bend and wind. Measure silhouette loss, draw batches, memory and p95 draw time. |
| [Visible indices](detail.md#submit-visible-triangles) | Run `blood run rakt.measure_visibility` on the same 10,000 bounds. Look forward from (0, 12, 270) and turn 180° at 1920 × 1080. Each coarse, medium or fine marker has 1, 2 or 4 triangles. Resident, culled and adaptive byte counts must match the selector totals in both views, with zero allocations for pre-sized appends. The reversed view must submit fewer markers. Counts measure CPU submission work, not frame time. |
| [Presentation clock](#presentation-clock) | Synthetic timestamps in an independent consumer. A cut and a skipped presentation break the timeline. Only the injected hitch exceeds one 60 Hz period. |
| [Look graph](looks.md) | Three presets over seven frames. Require 561,600 identical off pixels, twelve independent node disables, editor persistence, HDR, cuts, resize and distinct captures. Record passes, targets, bytes and elapsed ns. On Metal compare display channels against the portable reference and report available GPU µs. |
| [Frame attribution](frame-attribution.md) | Compare traced and untraced frames in 100 matched rounds. Recompute p50, p95, p99 and raw and wait-adjusted rankings from two saved Metal runs. Check the timeline, CLI and MCP. With `--metal`, repeat with a large upload, full-resolution reflection and 600 GPU intervals. |
| [Shot export](film.md) | Resume a ten-frame range spanning a burst and a cut at 24 and 30 fps. Require all 80 PNGs and 20 clock files to match uninterrupted exports byte for byte. Report render and output time in ns and process peak RSS in bytes. Repeat on Metal with `--metal`. |
| [Recorded pacing](agent.md#test-a-frame-budget) | Check the 30 and 60 Hz completion budgets, one-frame miss boundary, worst-frame neighbourhood and failure exit codes using existing recordings. The isolated Prism test injects a hitch into a clean control. |
| [Rolling pacing](agent.md#find-clusters-of-late-frames) | Scan 2,160 recorded completion intervals per profile at 30 Hz. Verify the first worst 30-frame window, three paced misses versus 30 with sync, the allowance boundary and invalid widths. Prism compares equal totals with different clustering. |
| [Static mesh reduction](reduction.md) | Bake three budgets for two surfaces. Check locked edges, winding, distance samples and tier sizes. Compare 181 paired 720p camera poses with a one-pixel limit. Report one sheet bake and the complete selection sweep in ns. |
| [Moving mesh detail](reduction.md#render-the-transition) | Compare full and adaptive camera velocity, silhouettes and light depth across 83 poses. Require 84 matched returns, two history resets and no lost feature beyond one pixel. On Metal, test 2,073,600 coverage choices against isolated tiers, report GPU microseconds and retain paired images under `mesh/` in the run directory. |
| [Recorded frame trace](agent.md#inspect-a-slow-frame) | Join both stored 2,160-frame completion traces by frame, check worst and explicit lookups, lap rollover and invalid inputs. The independent QA client compares [MCP](agent.md#query-a-recording-over-mcp) with the CLI for paced peak, paced 794 and sync 541, and checks rejection at 2161. No live GPU measurement. |
| [Stable surfaces](#check-stable-surfaces) | Follow opaque surfaces through the moving fence route. Reject one lost surface, one depth jump and one flash without flagging the clean route. Synthetic CPU data. |
| [Reproduction windows](replay-windows.md) | Record 56 offline frames and extract two-tick examples for a hole, depth jump, wrong mip, held RGB, jitter and a flash. Verify deterministic replay and the clean control. |
| [Bridge and timber](fracture.md) | Remove a pier, break a trunk at two heights, replay in a fresh process and measure worst update time. Compare supports, collision, walkable spans, events and fragment limits. |
| [Temporal fence](temporal.md) | 56 frames at three speeds with a four-frame pan. Compare native and reconstructed light against 64 samples per pixel. Require less error and shimmer in fast motion with trails on fewer than 2% of uncovered pixels. CPU reference only. |
| [Temporal fence on Metal](temporal.md#reproduce-the-gpu-check) | At two speeds and two input sizes, require less shimmer than both the native and matched spatial controls, lower pre-pan and pan error than native, and trails on fewer than 2% of uncovered pixels. Check 12 history transitions, 56 presentations and GPU p50 and p95 in µs. The portable suite validates the saved report only. |
| Courtyard CPU and geometry | 30 frames at each software render size, exact indexed reconstruction and 30 upload samples. Resident and per-frame bytes are separate. |
| [Particles](particles.md) | Run sprites, planar meshes, trails and ribbons with 10k, 100k and 1M particles on screen. Check emitter bursts, contacts, compaction, camera cuts, per-pixel overdraw, CPU time and peak RSS. With `--metal`, verify indirect draws and resource restoration and record device times. |
| [Forest seasons](seasons.md) | Compare dry and wet forest growth, spread limits, harvest and regrowth per hectare. Verify exact catch-up after 84 unloaded ticks. |
| [Prism opacity](cutout.md) | Preserve nearest-sample opacity coverage and compare IDs, color and depth on two masked planes in front of a cube in both draw orders. |
| [Prism](metal-consumer.md#switch-detail-while-keeping-vertices-on-the-gpu) | Swap indices while keeping vertices, draw only the sky, reject invalid indices and restore the original image byte for byte. |
| [Indexed program warmup](variants.md) | Deduplicate a four-use route in two slots. On Metal, compare the first load to a cache hit, verify eight frames and test both source replacement and build invalidation. |
| [Program archives](variants.md#background-loading) | Check byte limits and cache identity. Launch separate fresh and warm Prism processes on Metal, compare 240 live frames, require two strict archive hits, verify matched material and fallback images and exercise invalidation and cancellation. |
| [Prism opacity on Metal](cutout.md#metal-geometry-pass) | Check 80 images across views, mips, draw orders and sizes, then collect 120 moving camera GPU times and verify atlas reuse and replacement. |
| [Cutout materials](cutout.md#per-material-scene-masks) | Count passing texels at four levels for two independent cutoffs. On Metal compare 64 resolved images to opaque geometry with physical gaps, including isolated shadow and reflection views. Verify that 120 moving frames reuse the atlas and geometry. |
| [Alpine Pass](#alpine-pass) | Compare three geometry modes in both orders and check the images at four poses. |
| Last Light on Metal | Paired rescue captures and 192 GPU timestamps per lighting condition at 720p. |
| [Courtyard on Metal](platforms.md#courtyard-frame-pacing) | 30 offscreen submissions and 2,160 live frames per sync setting. Inspect p95 frame interval, counts above 33.3 ms and how often the window had focus. |

A pass means the stated checks succeeded. Timing is an observation. A GPU timestamp covers device work, submission measures CPU work to send a frame, and the live interval includes scheduling and display waits. Compare the same metric on the same hardware, resolution, build and settings. Look at the slowest 5% as well as the median.

## Alpine Pass

[Full detail](evidence/alpine-full.png) · [Adaptive detail](evidence/alpine-adaptive.png) · [Scene source](../examples/consumer/alpine/main.blood)

| Full detail after culling | Adaptive detail |
| --- | --- |
| ![Full-detail trees along the river](evidence/alpine-full.png) | ![The same river bend with three mesh tiers](evidence/alpine-adaptive.png) |

The fixed flight crosses 256 terrain chunks, 22,074 conifers and 2,442 rocks. All modes share the same shader, camera, 1920 × 1080 target and 101,275,648 bytes of vertex data. **Resident** draws every fine mesh. **Culled** drops objects outside an expanded view and keeps fine detail. **Adaptive** also selects from three index ranges per mesh. Compare the latter two to isolate the benefit of mesh detail.

With display sync off, each trial covers four stretches of the route. Discard 20 warmup frames and measure 75 per stretch, then repeat in reverse mode order for 1,800 measured frames. The frame clock includes selection, index preparation, uploads and waiting for Metal. The JSON separates those costs. At four fixed poses, the culled and resident PNGs must be byte-identical and the adaptive frame must differ. Inspect the images for lost silhouettes and abrupt transitions. Pixel differences alone cannot establish visual quality.

### Measured results

The [full desktop run](evidence/benchmarks.md) on [72270f4](https://github.com/notakshayp/rakt/commit/72270f4ad86730052756bdca8a378d23c9826957) passed 30 checks on an Apple Silicon Mac. This is the recorded rendering baseline. Later additions to the portable suite are shown in CI.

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

Extend the [portable checks](../bench/portable.blood), [fixtures](../bench/fixtures.blood) or [Metal checks](../bench/metal.blood) in Blood. Include a deterministic input, the units and sample count, validation for missing data and a row in this guide. Use the common report writer. Link the CI summary or a revision-specific report from the pull request and state which hardware checks were skipped. Keep raw outputs under `out` and only publish reviewed evidence. Older individual experiments are in the [verification journal](status.md).

## Adaptive quality

The [Valley route](valley.md) compares 640 live software frames, 16 paired captures, gameplay probes and target memory with the controller enabled and disabled. See **Measured quality** in the shared report.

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

Run `blood run rakt.bench` or `blood run prism.presented` in the [exported SDK](visibility.md). The [eight-frame control](../examples/consumer/prism/presented.blood) has zero misses. Delaying only frame 38 by 48,000 µs leaves four usable intervals, one miss and a 64,000 µs peak at tick 4. Input delay p95 is 56,000 µs across five known samples. These are synthetic checks for [#67](https://github.com/notakshayp/rakt/issues/67). The recorded courtyard reports measure completion and cannot supply these clocks.

Pass consecutive, positive frame IDs to [`rakt.timing.presented_route`](../engine/presentation.blood). Include a row for every attempt. Use actual presentation times and the corresponding input sampling times in microseconds on the same monotonic clock. Mark the first frame after a cut. Use `.None` for a skipped presentation or unknown input. Input delay measures sample to display, excluding any delay before sampling.

The report preserves frame IDs and simulation ticks, including resets. A cut suppresses the incoming interval. A skip suppresses both adjacent intervals and has no input delay. Check skipped counts alongside misses. Each interval strictly over one period counts once. Nearest-rank percentiles use only known values. The first longest interval wins ties. Unknown delays remain null, including the entire input summary when no sample is known.

The query rejects missing frame IDs, non-increasing presentation times, input after presentation, rates outside 1–1,000,000 Hz and routes without a usable interval. It runs offline and does not collect device timestamps.

## Check stable surfaces

Run `blood run prism.surface_route` in the [standalone export](visibility.md) or `blood run rakt.bench` at the repository root. The [Prism fixture](../examples/consumer/prism/surface_route.blood) checks 55 adjacent pairs of the 64 × 48 fence sequence for [#67](https://github.com/notakshayp/rakt/issues/67). The clean run compares 141,281 eligible pixels with zero defects. For a minimal replay use frames 24 and 25, fast motion at rate 1 and 16-phase jitter. On frame 25 the fixture changes the surface ID, doubles depth and raises green at x = 54, 55 and 56 respectively on row 20. Expect 2,424 eligible pixels, one defect of each kind and first index 1,334. Coordinates and frame IDs start at zero.

Call [`rakt.temporal.check_surfaces`](../engine/surface_check.blood) with two adjacent clean frames and the candidate at the second pose and jitter. Split at skips. The control supplies motion and previous depth so a broken candidate cannot hide a hole. The nearest reprojected opaque sample must match the control ID and expected previous depth within 5%. Each eligible pixel counts once, testing ID or opacity first, then relative depth error (here 1%), then absolute error per linear RGB channel (0.1). A value exactly at the tolerance passes. Use a different ID or zero opacity with finite positive depth for missing coverage.

Treat `None` as insufficient evidence. Cuts, resizes, invalid buffers and zero stable samples cannot pass. These synthetic checks require matched controls and do not measure GPU speed, identify a wrong mip or detect repeated display frames.

## Check texture detail, held images and camera jitter

From the same standalone export run `blood run prism.route_faults`. The [moving fence](../examples/consumer/prism/route_faults.blood) uses 56 frames at 64 × 48 and the same 16-phase offset sequence. The test runs all 55 clean pairs before making three independent changes to frame 25. The `stable` array gives the number of eligible pixels per pair, starting with frames 0 and 1. Replay from `replay_from` through `frame` inclusive.

| Change at frame 25 | Expected result for frames 24–25 |
| --- | --- |
| Report atlas mip 3 where the footprint selected 2 | One wrong mip at pixel 1,334 |
| Copy every RGB channel from frame 24 while advancing the simulation | `repeated` is true |
| Resample a quarter pixel away from the scheduled horizontal offset | `jitter` is true at a 0.1 px tolerance |

Use [`check_route_pair`](../engine/route_check.blood) with two consecutive clean views and a candidate matching the second frame and tick. Supply camera pose, axial depth in metres, motion in pixels, offsets and optional presentation interval in microseconds. Record texture probes in increasing pixel order with the same asset, mesh tier, projected footprint and atlas level count. Levels are absolute, starting at zero. A fallback belongs in the clean control if intentional. A missing resident level or a different sampled level counts as a fault on a stable, matching opaque surface. Read `expected_probe` and `actual_probe` to inspect the first mismatch.

The camera check reprojects stable control pixels through the measured pose and compares the maximum horizontal or vertical deviation to tolerance. Y increases upward. Exact RGB repetition counts only when a stable control pixel changed. A static scene can remain identical. Use the surface check above for holes, depth and brightness. A skip, cut into the target frame, invalid data, mismatched probes or no stable surfaces returns `None`. Zero comparable probes leaves mip selection unverified.

This portable CPU fixture uses the atlas planner and synthetic frame metadata. Its mip probe represents a recorded sampling decision. It cannot verify hardware texture reads, clock accuracy, or repeats introduced by the display compositor.
