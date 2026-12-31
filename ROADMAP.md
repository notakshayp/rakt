# Roadmap

## Engine development plan

[Planning issue #19](https://github.com/notakshayp/rakt/issues/19) · [Current capabilities](#engine-checklist) · [Playable milestones](#milestones) · [Benchmark guide](docs/benchmarks.md)

**Rakt owns the shared systems.** A separate game supplies art, rules, seeds, authored landmarks and quality bounds. It imports a versioned public package in its own namespace. It should never have to copy a renderer, reach into private GPU handles or implement an engine feature just to upgrade. Demonstrations stay marked experimental until a second package can reproduce the capability through that interface.

**First route.** Turn away from a stand of trees. Frustum culling should remove their triangles from the main view before submission. The lake can still reflect them and a light can still cast their shadows. Walk behind a ridge to test occlusion separately. Walk back to check detail changes and the return of hidden objects. Audio, AI and collision continue independently of camera visibility.

**How to read this plan.** The five delivery phases group related work. Agent tools, profiling and tests run through all five. Build prerequisites such as asset import, scene IDs and collision queries when their first consumer needs them. The issues below describe the work and its acceptance tests. Use the checklist for what works today.

## Delivery order

[Technical research, failure cases and experiments](docs/engine-quality.md) · [P0](https://github.com/notakshayp/rakt/issues?q=is%3Aissue+is%3Aopen+label%3AP0) · [P1](https://github.com/notakshayp/rakt/issues?q=is%3Aissue+is%3Aopen+label%3AP1) · [P2](https://github.com/notakshayp/rakt/issues?q=is%3Aissue+is%3Aopen+label%3AP2)

We reviewed 56 open issues on 24 December 2026. Visible defects, reproducible measurements and prerequisites for a playable route come first. P1 extends the working pipeline. P2 contains expensive simulation or scale work that needs a measured case. The tables below describe execution order within a priority. A feature may need more than one pull request. Each contributor owns one active issue at a time.

| Work in order | Issues | Evidence that unlocks the next group |
|---|---|---|
| P0 · repair the flight | [#63](https://github.com/notakshayp/rakt/issues/63) terrain and crowns, [#64](https://github.com/notakshayp/rakt/issues/64) stone repeats, [#65](https://github.com/notakshayp/rakt/issues/65) downwash and lights | Matched moving samples, fixed ground probes, repeat measurements, high-altitude controls, independent importing game and GPU cost. |
| P0 · make quality measurable | [#54](https://github.com/notakshayp/rakt/issues/54) timeline, [#67](https://github.com/notakshayp/rakt/issues/67) temporal regression fixtures, [#66](https://github.com/notakshayp/rakt/issues/66) film profile | Connect presented frames to simulation, submission and GPU work. Compare film sequences after seeks, cuts and pre-roll. Use the initial P1 device protocol [#76](https://github.com/notakshayp/rakt/issues/76) from the first test. |
| P0 · remove unstable frame costs | [#3](https://github.com/notakshayp/rakt/issues/3) renderer, [#11](https://github.com/notakshayp/rakt/issues/11) frame queue, [#12](https://github.com/notakshayp/rakt/issues/12) resident geometry, [#13](https://github.com/notakshayp/rakt/issues/13) foliage, [#17](https://github.com/notakshayp/rakt/issues/17) multiple passes, [#68](https://github.com/notakshayp/rakt/issues/68) pipeline warmup, [#69](https://github.com/notakshayp/rakt/issues/69) mips | Two independent views consume stable buffers, no missing silhouettes or first-use shader stalls. Check memory, tails and input latency. |
| P0 · preserve motion | [#23](https://github.com/notakshayp/rakt/issues/23) mesh transitions, [#27](https://github.com/notakshayp/rakt/issues/27) temporal reconstruction | Slow and rapid reversals, foliage motion, camera cuts, a shoreline, ground contact and disocclusion pass the same camera tests. |
| P1 · scale the renderer | [#75](https://github.com/notakshayp/rakt/issues/75) resource graph, [#21](https://github.com/notakshayp/rakt/issues/21) occlusion, [#22](https://github.com/notakshayp/rakt/issues/22) instancing, [#25](https://github.com/notakshayp/rakt/issues/25) materials, [#26](https://github.com/notakshayp/rakt/issues/26) lights, [#55](https://github.com/notakshayp/rakt/issues/55) quality control, [#76](https://github.com/notakshayp/rakt/issues/76) sustained device trials | Compare GPU time, bytes, image quality and misses on open and occluded routes. Keep a portable direct-draw fallback. |
| P1 · populate a world | [#28](https://github.com/notakshayp/rakt/issues/28) tasks, [#29](https://github.com/notakshayp/rakt/issues/29) terrain and drainage, [#31](https://github.com/notakshayp/rakt/issues/31) streaming, [#33](https://github.com/notakshayp/rakt/issues/33) forests, [#36](https://github.com/notakshayp/rakt/issues/36) weather and wind, [#38](https://github.com/notakshayp/rakt/issues/38) water | Revisit seeded cells in a different order. No cracks, disappearing roots, simulation resets or unbounded residency. |
| P1 · effects and art direction | [#70](https://github.com/notakshayp/rakt/issues/70) GPU particles, [#71](https://github.com/notakshayp/rakt/issues/71) transparent coverage, [#72](https://github.com/notakshayp/rakt/issues/72) material and filter nodes | Bound particle births and screen coverage. Compare physical, stylized and film looks from identical inputs. |
| P1 · play and animate | [#39](https://github.com/notakshayp/rakt/issues/39) entities, [#40](https://github.com/notakshayp/rakt/issues/40) collision, [#43](https://github.com/notakshayp/rakt/issues/43) animation, [#73](https://github.com/notakshayp/rakt/issues/73) pose budget and compression, [#45](https://github.com/notakshayp/rakt/issues/45) audio, [#46](https://github.com/notakshayp/rakt/issues/46) controls, [#47](https://github.com/notakshayp/rakt/issues/47) saves | Keep controller, contacts, markers, sound and saves correct at reduced visual update rates. |
| P1 · ship and diagnose | [#48](https://github.com/notakshayp/rakt/issues/48) imports, [#51](https://github.com/notakshayp/rakt/issues/51) platform packages, [#74](https://github.com/notakshayp/rakt/issues/74) bundle and patch audits, [#53](https://github.com/notakshayp/rakt/issues/53) agent tools, [#56](https://github.com/notakshayp/rakt/issues/56) generated tests | Two clean cooks, minimal delta after one change, staged install, offline launch, rollback and a minimized replay from the shipped package. |
| P2 · expand with evidence | [#24](https://github.com/notakshayp/rakt/issues/24) virtual geometry, [#30](https://github.com/notakshayp/rakt/issues/30) caves, [#32](https://github.com/notakshayp/rakt/issues/32) persistent exploration, [#34](https://github.com/notakshayp/rakt/issues/34) ecosystems, [#35](https://github.com/notakshayp/rakt/issues/35) indirect light, [#37](https://github.com/notakshayp/rakt/issues/37) weather accumulation, [#41](https://github.com/notakshayp/rakt/issues/41) cloth, [#42](https://github.com/notakshayp/rakt/issues/42) fracture, [#44](https://github.com/notakshayp/rakt/issues/44) crowds, [#49](https://github.com/notakshayp/rakt/issues/49) editor, [#50](https://github.com/notakshayp/rakt/issues/50) multiplayer, [#52](https://github.com/notakshayp/rakt/issues/52) extensions, [#57](https://github.com/notakshayp/rakt/issues/57) end-to-end world | Promote one group when an importing game demonstrates the need and the earlier gates stay green. |

**First hardware target.** Start with a 16 GB M5 MacBook Air, a 720p live baseline and 33.33 ms p95 frame intervals. Try 16.67 ms after stable image quality and sustained measurements. Render film at fixed settings regardless of wall time. Keep Windows D3D12 and Linux Vulkan behind the same capability and validation contracts. Validation remains open until each device has a recorded run.

## Capability areas

### 1. Rendering and visibility

Start with a public renderer and a portable reference. [Projected detail and frustum tests](docs/detail.md) already select tiers per view. Use the same camera route to separate savings from culling, detail selection and streaming.

| Existing renderer work | Required evidence |
| --- | --- |
| [#3 Native renderer](https://github.com/notakshayp/rakt/issues/3) | Run a playable outdoor route with a documented frame budget. |
| [#11 Frame queue](https://github.com/notakshayp/rakt/issues/11) | Check latency and ordered completion with multiple frames in flight. |
| [#12 Resident chunks](https://github.com/notakshayp/rakt/issues/12) | Keep independent camera, reflection and shadow lists with separate clip planes. |
| [#13 Foliage cutouts](https://github.com/notakshayp/rakt/issues/13) | Preserve holes in depth, ID and shadow buffers. |
| [#17 Public multipass rendering](https://github.com/notakshayp/rakt/issues/17) | Build a standalone scene using the engine’s passes with no custom platform code. |

| Engine capability | Standalone acceptance test |
| --- | --- |
| [#20 Build visible index streams from engine frustum and LOD decisions](https://github.com/notakshayp/rakt/issues/20) | Move Alpine to the public operation. Compare the resulting bytes with a simple reference for each mode and show how many triangles are omitted when the camera turns. |
| [#21 Cull objects hidden by opaque geometry using hierarchical depth](https://github.com/notakshayp/rakt/issues/21) | Compare depth and object IDs to an unculled reference during a ridge crossing and a fast turn. Report CPU and GPU cost in open and occluded scenes. |
| [#22 Batch repeated meshes and drive instance culling on the GPU](https://github.com/notakshayp/rakt/issues/22) | Sweep 1, 1,000 and 100,000 instances, verify selected IDs and compare draw calls, uploads, GPU time and p95 frame time. |
| [#23 Generate mesh LODs and blend transitions without silhouette pops](https://github.com/notakshayp/rakt/issues/23) | Approach and retreat from trees, a cliff and thin railings. Publish matched sequences, projected error, triangle counts and transition cost. |
| [#24 Stream virtualized geometry by projected error and page budget](https://github.com/notakshayp/rakt/issues/24) | Fly from a valley to a scanned rock at arm’s length. Check for gaps and compare screen error, peak memory, upload stalls and p95 against a resident reference. |
| [#25 Share physical materials across rendering, collision and sound](https://github.com/notakshayp/rakt/issues/25) | Wet one of two identical stone slabs. Verify shading, sliding and impact sound change on that slab only and survive a reload. |
| [#26 Render local lights, shadows and reflections across moving views](https://github.com/notakshayp/rakt/issues/26) | Verify a finite lamp cannot light a distant ridge and a reflected post survives a camera tilt. Compare shadow and reflection coverage, memory and pass timings. |
| [#27 Stabilize thin geometry with anti-aliasing and temporal reconstruction](https://github.com/notakshayp/rakt/issues/27) | Record a moving fence and a sudden pan. Measure shimmer, ghost trails and GPU time for native and reconstructed frames. |
| [#28 Schedule cancellable engine jobs and track memory lifetimes](https://github.com/notakshayp/rakt/issues/28) | Unload a scene mid-build, inject failed and delayed jobs and compare replay state with a single-worker run. Report peak bytes and main-thread wait. |

### 2. Worlds and streaming

Build the world in reproducible tiles. Verify that terrain, collision, vegetation and distant proxies agree when a player crosses a cell, teleports or returns after an edit.

| Engine capability | Standalone acceptance test |
| --- | --- |
| [#29 Generate seeded mountains, valleys, erosion and drainage networks](https://github.com/notakshayp/rakt/issues/29) | Build two seeds in forward, reverse and shuffled order. Compare shared edges, catchments, checksums, time and peak memory. Show a second landscape from settings alone. |
| [#30 Carve traversable caves and persist local terrain deformation](https://github.com/notakshayp/rakt/issues/30) | Tunnel across a tile boundary, walk through, save, unload and return. Check both collision directions, changed tile counts and update latency. |
| [#31 Partition and stream large worlds within CPU and GPU budgets](https://github.com/notakshayp/rakt/issues/31) | Cross boundaries on foot and by fast flight, reverse and teleport. Report resident cells, proxy draws, peak memory and p95 and p99 hitches against an all-resident control. |
| [#32 Support unbounded seeded exploration with persistent world edits](https://github.com/notakshayp/rakt/issues/32) | Travel far from the origin and revisit after save and restart. Measure jitter, disk growth and peak memory, and compare restored state to the original session. |
| [#33 Scatter and render interactive forests, grass and ground cover](https://github.com/notakshayp/rakt/issues/33) | Walk from grass to a summit and return with a changed streaming order. Check placement hashes, floating plants, transition artifacts, draw calls and memory. |
| [#34 Simulate ecosystem growth, fire and regrowth across streamed cells](https://github.com/notakshayp/rakt/issues/34) | Replay a dry and wet season with the same ignition. Compare burn area, surviving populations, regrowth and state after reload. Measure time per simulated hectare. |

### 3. Light, weather and water

Connect lighting and weather to the same surfaces, water queries and streaming cells. Verify shelter, immersion and exposure on a route from a ridge into a cave.

| Engine capability | Standalone acceptance test |
| --- | --- |
| [#35 Add real-time indirect light with a controllable performance budget](https://github.com/notakshayp/rakt/issues/35) | Move a bright panel between two rooms and transition from outdoors to a cave. Compare light leaks, convergence, GPU time and memory with a reference. |
| [#36 Drive time of day, volumetric clouds, fog and wind from one atmosphere](https://github.com/notakshayp/rakt/issues/36) | Replay dawn through night from a valley and inside shelter. Compare visible range, shadow direction, wind samples, temporal stability and GPU cost. |
| [#37 Simulate rain runoff, puddles, snow, footprints and flooding](https://github.com/notakshayp/rakt/issues/37) | Run a storm, freeze and thaw through a covered path. Check mass accounting, dry areas, footprints, stream height and replay state under two frame rates. |
| [#38 Unify ocean, lake, river, waterfall and underwater simulation](https://github.com/notakshayp/rakt/issues/38) | Float a marker downstream, cross a waterfall and submerge at two lake heights. Verify continuity, immersion events, reflected IDs, frame times and CPU query cost. |

### 4. Simulation and gameplay

Use stable scene IDs and a fixed simulation clock. Demonstrate that rendering quality can change without changing a recorded contact, decision or gameplay event.

| Engine capability | Standalone acceptance test |
| --- | --- |
| [#39 Provide scene entities, prefabs, events, cameras and gameplay components](https://github.com/notakshayp/rakt/issues/39) | Instantiate two prefabs, drive a switch and follow a moving character. Reload the scene, replay input and compare transforms, event order and entity counts. |
| [#40 Build 3D collision queries, rigid bodies, constraints and character movement](https://github.com/notakshayp/rakt/issues/40) | Replay a high-speed impact, a joint chain and a stair climb. Bound penetration, energy drift, query cost and missed collisions under variable render rates. |
| [#41 Simulate cloth, articulated ragdolls and animation handoff](https://github.com/notakshayp/rakt/issues/41) | Apply the same impulse during a walk, recover from a fall and pass a cape through a door. Check joint limits, clipping, continuity, stability and simulation time. |
| [#42 Fracture objects and simulate progressive structural collapse](https://github.com/notakshayp/rakt/issues/42) | Remove a bridge support and strike a tree at different heights. Compare surviving connectivity, debris count, restored state and worst-frame cost. |
| [#43 Animate skeletal characters with blending, IK, motion matching and procedural movement](https://github.com/notakshayp/rakt/issues/43) | Run a turn, uphill sprint, jump, landing and reach. Measure foot sliding, target error, contact timing and cost across crowd sizes. |
| [#44 Navigate streamed worlds with perception, behaviour trees and crowd avoidance](https://github.com/notakshayp/rakt/issues/44) | Route a crowd through a doorway, obstruct it and trigger an offscreen sound. Verify rerouting, deterministic events, stuck counts and CPU time. |
| [#45 Mix spatial audio with occlusion, reflections and streaming](https://github.com/notakshayp/rakt/issues/45) | Walk behind a wall, into a cave and outdoors. Compare left and right levels, impulse responses, event ticks, underruns and memory to a reference. |
| [#46 Route remappable input and accessible UI across devices](https://github.com/notakshayp/rakt/issues/46) | Finish the same menu and gameplay task with two input devices and via headless actions. Check stuck inputs, long translations, focus order and frame cost. |
| [#47 Save and migrate versioned game state independently of replay recordings](https://github.com/notakshayp/rakt/issues/47) | Save during an unloaded-cell transition, interrupt the next write, migrate an older fixture and compare restored events, byte size and stall time. |

### 5. Authoring and shipping

Ship a working offline project first. Verify that a clean install can open, edit, save, build and launch a level before enabling network play or loading optional extensions.

| Engine capability | Standalone acceptance test |
| --- | --- |
| [#48 Import, compress and hot-reload versioned game assets](https://github.com/notakshayp/rakt/issues/48) | Edit a texture during play, break a model reference and recover. Compare cooked fingerprints, reload time, resident bytes and changed assets. |
| [#49 Author and debug levels through an editor and public project API](https://github.com/notakshayp/rakt/issues/49) | Build a level from a blank project. Edit a prefab, undo and redo, then reopen and replay in a standalone build. Compare state and edit latency. |
| [#50 Replicate gameplay with prediction, reconciliation and interpolation](https://github.com/notakshayp/rakt/issues/50) | Run two clients under delay, jitter, packet loss and reconnect. Compare final state, correction size, bytes per tick and input response to local replay. |
| [#51 Package standalone games and validate platform backends](https://github.com/notakshayp/rakt/issues/51) | Build and launch a clean sample per supported target, compare replay and asset hashes and record package size, start time, supported features and blockers. |
| [#52 Expose versioned engine extensions and a compatibility test kit](https://github.com/notakshayp/rakt/issues/52) | Build a separately packaged component, replace its version and exercise rejection and recovery. Verify lifecycle counts and a clean shutdown. |

### Across all phases. Agent tools and performance

Start with the existing [agent protocol](docs/agent.md). Every public operation needs an inspectable result, a repeatable test and a clear failure state. Track CPU and GPU cost separately. Label skipped hardware checks explicitly.

| Engine capability | Standalone acceptance test |
| --- | --- |
| [#53 Expose world authoring, inspection and replay through typed agent tools](https://github.com/notakshayp/rakt/issues/53) | Reproduce a visual defect, inspect its source, apply an edit, rewind and verify twice in a separate package. Compare CLI and MCP results and test disconnect during held input. |
| [#54 Explain slow frames with linked CPU, GPU and memory traces](https://github.com/notakshayp/rakt/issues/54) | Inject a large upload and an expensive reflection separately. Verify attribution and report p50, p95, p99, peak memory and enabled versus disabled trace cost. |
| [#55 Scale quality automatically within frame-time and memory budgets](https://github.com/notakshayp/rakt/issues/55) | Replay alternating heavy and light views under 30 and 60 FPS targets. Compare matched images, p95 frame times, memory, recovery delay and oscillations. |
| [#56 Explore generated worlds headlessly and minimize reproducible failures](https://github.com/notakshayp/rakt/issues/56) | Plant known defects in a public fixture. Verify detection and clean controls, reproduce minimized failures twice and report coverage and elapsed time. |
| [#57 Validate and package an agent-authored open world end to end](https://github.com/notakshayp/rakt/issues/57) | Replay fixed routes, emit before and after images, frame-time percentiles, memory and defect reports, and launch the packaged build. Record the exact tested hardware and resolution. |

### Release evidence

Use original, redistributable scenes in CI. Include a headless run and a standalone package using the public API. Record exact revisions, seeds, inputs, hardware, internal and output resolution, and measured frame percentiles. For visual changes compare matched captures and pass IDs. For performance changes report memory, uploads, CPU and GPU times, plus any regressions. Keep private game code, assets and paths outside this repository.

The initial outdoor target in [#3](https://github.com/notakshayp/rakt/issues/3) is p95 at or below 33.3 ms at 1280 × 720 on Apple M5 after warm-up. The 60 FPS stretch goal has a 16.7 ms frame budget. Treat the 64 km² world as a future integration test. An offscreen capture or a short CPU benchmark alone cannot establish a sustained frame rate.

## Milestones

| Stage | Exit test | State |
| --- | --- | --- |
| M0 | A clean checkout builds and runs a native Blood test | Tested on Apple Silicon |
| M0.1 | External tool discovery, movement, gate inspection, rewind, replay twice | Tested via qa/client.blood |
| M1 | Live window, resize, control handoff and second client attachment | Window and visible stdio work. Reattachment remains open |
| M2 | Play Ember, replay, catch altered input, take control and pin a comment | Tested in the packaged Mac viewer and external client |
| M3 | A 3D courtyard, camera, collision, bell and gate repair | [Playable](docs/evidence/lookout.mp4). Mono distance gain and roof attenuation only |
| M4 | The Fourth Bell, a monsoon walk with delayed footsteps and an unseen reply | Planned |
| M5 | Independent package consumer and shipping tools | [Prism](docs/metal-consumer.md) builds separately. Shipping tools pending |
| M6 | Linux, then Windows, web and mobile probes | Linux headless passed. [Windows x64](docs/windows.md) plays Last Light and the CPU games. Web linker blocked |
| M7 | Create, edit, reopen and ship a level | Planned |

The next M1 test is a second local observer attaching to an existing visible session and surviving a disconnect during a held input. Preserve single-writer ownership, scope the transport to the user and clear held inputs on transfer.

## Engine checklist

A checked item names a specific working path. Open items describe the next missing capabilities. See the [verification journal](docs/status.md) for the tests and [host record](docs/platforms.md) for platform limitations.

| Subsystem | ✓ Working today | ☐ Still to build or verify |
| --- | --- | --- |
| Clock and app | Fixed 60 Hz ticks, bounded catch-up, pause, step, restart, resize and exit | Sleep recovery, interpolation, focused-window pacing follow-up |
| Platform and input | Apple Silicon and Windows x64 windows, keyboard actions, drag and arrow free look, release on blur | Pointer picking, gamepads, remapping, touch and haptics |
| Math and memory | 2D boxes, 3D vectors, camera transforms and bounded recordings | General transforms, rays, lifetime counters, jobs and cancellation |
| Scenes and entities | Compiled games, surface IDs, events and reversible mask and gate edits | Dynamic entities, hierarchy, prefabs, scene serialization and persistent edits |
| 2D graphics | CPU pixels, shapes, rain, particles, text, PNG capture | Texture atlas, spritesheets, tilemaps, layers and batching |
| GPU and 3D | CPU mesh rasterization, depth, clipping, procedural materials, shadows, reflections, fog and [multi-sample photo mode](docs/evidence/focus.png). [Offscreen Metal mesh and surface comparison](docs/evidence/metal.json), [live indexed Metal courtyard](docs/platforms.md#live-metal-courtyard), [per-view mesh detail](docs/detail.md), [Alpine Pass](docs/benchmarks.md#alpine-pass), [Last Light sunset and night](docs/last-light.md), [pacing traces](docs/platforms.md#courtyard-frame-pacing) | Imported meshes, skinning, smooth LOD transitions, textures, PBR and live antialiasing |
| Physics | Gravity and floor bounce, axis-aligned overlaps, layers, trigger masks and courtyard blocking | Casts, broad phase, rigid bodies, constraints, slopes and continuous collision |
| Characters and animation | Keyboard movement and procedural spark and bell motion | General 3D controller, skeletons, clips, blending, IK and ragdolls |
| Sound | Offline mono mixing, WAV capture and five audible pickup chimes. Bell distance gain and roof attenuation | Verify device output, add streaming, buses, panning and spatial occlusion |
| Game AI and worlds | Procedural 3D gorge, trees, waterfall and weather | Perception, steering, pathfinding, behaviour, terrain and streaming |
| UI and accessibility | Pixel font, title, score, objective prompts, bell captions, win and loss screens | Scalable layout, focus traversal, captions, localization and motion preferences |
| Assets and saves | Procedural artwork, versioned input tapes, atomic writes | Image, WAV and glTF import, dependency graph, hot reload, save slots and migrations |
| Agent access | Local MCP and CLI, project discovery, input, inspection, PNG and WAV capture, depth and surface views, pixel picking, focused stills, voice inspection and checkpoints | Second client attach, reconnect, permissions and persistent authoring |
| Watch | Visible host, takeover, replay stepping and frame notes with replies | Persistent conversation, timeline seek and side-by-side live replays |
| Tests and profiling | Scenarios, divergent tick detection, image checks and independent client comparison and CPU frame sampling | Random exploration, failure reduction, GPU timings, allocation and frame budgets |
| Editor and distribution | Separate game executable and ad-hoc Mac app bundle | Project generator, independent consumer, editor, signing and additional native backends |
| Games | [Gate investigation](docs/evidence/investigation.jsonl), [Ember](docs/evidence/ember.gif) and [The Fourth Bell courtyard](docs/evidence/lookout.png) | Traversable bridge, three bells, player lamp, delayed footsteps and the unseen answer |

Networking, multiplayer and plugins come after offline play and packaging.
