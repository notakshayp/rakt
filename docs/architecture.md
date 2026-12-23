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

The root package has separate namespaces. Engine code in engine owns reusable input, geometry, audio synthesis and pixels. It never imports games. The two games own objectives and art. The host in agent binds these to a single tick function and exposes the registry to both transports. The separately compiled qa package talks to executables over pipes and cannot reach game internals.

Coordinates are integer logical pixels, with origin at bottom left, positive x right and y up. A Body is an axis-aligned square with half extent radius. An inclusive overlap and a nonzero layer-mask intersection produce contact. The courtyard latches on the first contact so walking beyond the plate cannot close the door on the player.

Every frame drains at most 64 native events and reads at most 4096 bytes of pending MCP input, then advances simulation, synthesizes presentation cues and presents the resulting frame. Human time uses monotonic nanoseconds with catch-up clamped to 100 ms. Agent time changes only through commands. Title waits consume no recording budget in human mode. The tape holds at most 3600 ticks. Restart at the cap. All state belongs to a single process and thread. No live snapshot is serialized as a memory dump.

A new backend must map physical events to the same Input, release on focus loss, feed human_step or the tool registry, call draw without mutating the world and own native resources until shutdown. Repeat the fixture, resize, focus and EOF tests before advertising it. See platform/mac.blood for the current adapter.
