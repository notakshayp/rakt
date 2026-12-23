# One input path

```mermaid
flowchart TD
    A[Agent over stdio] --> H[Session and typed operations]
    B[JSON CLI] --> H
    C[Mac keyboard] --> O[Input ownership]
    O --> H
    H --> T[Fixed tick]
    T --> G[Game rules]
    G --> E[Motion and contact]
    G --> R[Record canonical state]
    R --> V[Verify from spawn]
    V --> T
    G --> D[Draw RGB frame]
    D --> P[PNG capture]
    D --> W[AppKit presentation]
```

The root package has separate namespaces. Engine code in engine owns reusable input, geometry, audio synthesis and pixels. It never imports games. The games own objectives and art. The host in agent binds these to a single tick function and exposes the registry to both transports. The separately compiled qa package talks to executables over pipes and cannot reach game internals.

2D coordinates are integer logical pixels, with origin at bottom left, positive x right and y up. A Body is an axis-aligned square with half extent radius. An inclusive overlap and a nonzero layer-mask intersection produce contact. The courtyard latches on the first contact so walking beyond the plate cannot close the door on the player.

Every frame drains at most 64 native events and reads at most 4096 bytes of pending MCP input, then advances simulation, synthesizes presentation cues and presents the resulting frame. Human time uses monotonic nanoseconds with catch-up clamped to 100 ms. Agent time changes only through commands. Title waits consume no recording budget in human mode. The tape holds at most 3600 ticks. Restart at the cap. All state belongs to a single process and thread. No live snapshot is serialized as a memory dump.

A new backend must map physical events to the same Input, release on focus loss, feed human_step or the tool registry, call draw without mutating the world and own native resources until shutdown. Repeat the fixture, resize, focus and EOF tests before advertising it. See platform/mac.blood for the current adapter.

## The 3D path

The game stores integer centimetres and degrees. Rendering converts to metres and radians, with +X right, +Y up and +Z forward at zero yaw. Positive yaw turns toward +X. The camera projects both triangle windings, clips across the near plane and interpolates reciprocal camera depth. The nearest surface writes RGB and a surface ID together. A pick uses the same pixel center, camera basis and depth to recover a world point. Rain, halos and captions cannot steal an interaction.

The game submits geometry to the view, a mirrored view for puddles, and a light view for shadow tests. Grass and crown bounds can reject an entire cluster. A 2 × 2 depth comparison softens the shadow edges. The [renderer](../engine/spatial.blood) has no knowledge of doors or objectives. [The scene](../games/ridge.blood) owns the materials and [the game](../games/lookout.blood) owns movement and gate clearance. Collision uses bounded ground-plane regions. The bridge across the valley is scenery.

The diagnostic views use the same opaque geometry pass as the game. The optional [Metal check](platforms.md#apple-silicon-metal-readback) also collects each triangle before near clipping. Four little-endian floats hold clip coordinates, with near distance in Z and camera distance in W. A fifth word holds 8-bit surface ID and RGB. Metal clips and depth-tests this stream independently. Both renderers can then answer which surface won at a given pixel. The normal game skips collection.

The [photo lens](../engine/lens.blood) reprojects the selected pixel into world space, then the game aims a longer lens at that point. The camera moves across a disc. Each offset also shears the projection so the plane at the selected distance stays fixed. The reflected camera mirrors the vertical displacement and pixel jitter. Each sample uses the same simulation tick. The exposure accumulator averages squared channels and takes their square root, an approximation to averaging linear light. It retains sums and one sample at a time. Gameplay keeps its original projection.

Format 1 tapes keep existing 2D playback. Per-frame marks now have an optional `lookout` field. New 2D output encodes that field as null. Replays compare state, never pixel colors, time spent rendering or audio device timing. Sound uses 400 mono samples per tick. The WAV includes rain, footsteps, the latch and the bell. AppKit triggers the three foreground cues from live events.

## Live courtyard presentation

One Blood renderer owns the device, queue, render pipelines, depth state, geometry buffers, Metal layer and three color/depth target pairs for a window. The [shared mesh](../engine/indexed.blood) retains the raw position and color/group bits. Static indices and vertices are uploaded once, including the bridge, waterfall geometry, buildings and decorations. [Measured geometry bytes](evidence/stream.json) cover those two buffers and the changing vertex stream. The moving triangle stream, camera records and HUD are rebuilt per frame. The [renderer](../platform/renderer.blood) submits light, reflection and main views. The [shader](../games/ridge.metal) resolves lighting, wet stone, fog, rain and the HUD to the drawable. Command completion is synchronous. Only QA reads pixels back.

A camera-independent mesh submits all faces for reuse from different directions. The CPU reference culls against each camera and retains deterministic pixel picking. Changing renderer leaves input ownership, simulation tick, recording and sounds untouched. The view hides the Metal layer during software rendering. On failed presentation the same tick is redrawn on the CPU. The [device test and capture instructions](platforms.md#live-metal-courtyard) describe the limits.
