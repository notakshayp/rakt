# Roadmap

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
| M6 | Linux, then Windows, web and mobile probes | Linux headless passed. Web linker blocked |
| M7 | Create, edit, reopen and ship a level | Planned |

The next test is a second local observer attaching to an existing visible session and surviving a disconnect during a held input. Preserve single-writer ownership, scope the transport to the user and clear held inputs on transfer.

## Engine checklist

A checked item names a specific working path. Open items describe the next missing capabilities. See the [verification journal](docs/status.md) for the tests and [host record](docs/platforms.md) for platform limitations.

| Subsystem | ✓ Working today | ☐ Still to build or verify |
| --- | --- | --- |
| Clock and app | Fixed 60 Hz ticks, bounded catch-up, pause, step, restart, resize and exit | Sleep recovery, interpolation, focused-window pacing follow-up |
| Platform and input | Apple Silicon window, keyboard actions, drag and arrow free look, release on blur | Pointer picking, gamepads, remapping, touch and haptics |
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
