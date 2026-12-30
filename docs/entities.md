# Drive a scene from data

For many moving objects, see [entity columns](entity-columns.md). The same handles and existing levels feed the 100,000-row path.

[Public entity API](../engine/entities.blood) · [Switchyard levels](../examples/consumer/prism/switchyard.json) · [Prism rules](../examples/consumer/prism/switchyard.blood) · [Suite check](../bench/entities.blood)

Switchyard is a headless game in the independent Prism package. Walk to a switch, open a gate and board the station. Both levels, prefab values, parent references, switch wiring and camera targets come from JSON. No root game registration or renderer is involved.

## Play and inspect

Use Blood 0.0.19. From a committed checkout, export an isolated SDK and the consumer into a new folder.

```sh
stage=$(mktemp -d)
git archive HEAD examples/consumer | tar -xf - -C "$stage"
root="$stage/examples/consumer"
git archive HEAD LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal | tar -xf - -C "$root/kit"
cd "$root"
blood check
blood test
blood build prism.switchyard -o switchyard
./switchyard prism/switchyard.json
```

Type **R** or **L** to move, **E** to toggle the switch within a quarter metre, **N** to enter the station at the open gate or **Q** to quit. Press Enter to send a line. Each action emits one JSON snapshot. The camera follows entity 10. The marker, entity 11, stays one metre above it. Closing the switch removes the lamp. Reopening it reuses ID 40 with a fresh handle.

For an agent or a test, provide up to 128 actions as the second argument. Both runs reload the file independently, then compare every serialized snapshot including event order. The final report contains the complete first trace and the `equal` result. A mismatch returns a nonzero exit status.

```sh
./switchyard prism/switchyard.json RREEERRN
./switchyard prism/switchyard.json RRRRN
```

| Row | Input | Player and camera X | Entity count | Ordered changes |
| --- | --- | ---: | ---: | --- |
| 0 | Start | 0 | 5 | Enter, spawn 10, 11, 20, 30, 90 |
| 1–2 | RR | 1, 2 | 5 | Move player, then update child and camera |
| 3 | E | 2 | 6 | Assign 20, assign 30, spawn 40 |
| 4 | E | 2 | 5 | Assign 20, assign 30, remove 40 |
| 5 | E | 2 | 6 | Assign 20, assign 30, respawn 40 |
| 6–7 | RR | 3, 4 | 6 | Move to the open gate |
| 8 | N | 10 | 2 | Despawn six, exit yard, enter station, spawn 10 and 90 |

The closed-gate control ends at X = 3 with five entities. The [shared suite](benchmarks.md) checks both routes independently against expected positions, counts, event sequences and handle changes. The active route's `route_ns` and `replay_ns` each cover data decode, level validation, eight actions and snapshot collection. They exclude reading the file and serializing the diagnostics. These are two single wall-clock samples.

## Build a game with rakt.entities

- Declare a `Level` with positive, unique prefab and instance IDs. A `Prefab` supplies a component bit mask, local pose and signed game value. A present `Instance` override replaces the corresponding default, including zero. Each game defines component bits. The switch queries mask 2 and follows its stable link to the gate.
- Use `transition(mut world,level)` for typed data or `load(mut world,raw)` for one JSON level. A level accepts up to 256 prefabs and 1,024 instances. The JSON entry accepts up to 1 MiB. Missing prefabs, duplicate IDs, broken references, invalid poses and parent or follow cycles reject the whole load.
- Find entities by stable ID with `handle` or by component intersection with `query`. Mask zero means all. Results are ascending by ID. Use `read` with the current handle. Handles belong to one world. Scene epochs reject stale handles after a reload or transition. Serial numbers reject a removed entity's handle even if a new instance takes its ID.
- Supply game rules as a function from the immutable `World` and your input type to a typed `Commands` batch. Call `step(mut world,commands)` once per simulation tick. It applies placements, value assignments, removals and spawns in that order. Within a phase, command order wins. Remove dependents before targets. Failed commands leave the previous world, tick and events intact.
- Parent transforms compose translation in metres, yaw in radians and positive uniform scale. A rig follows its target instead of having a second parent. After all edits the engine resolves dependencies, then `camera` returns a renderer-ready spatial camera. The implementation is intended for small levels and copies the world to publish a validated tick.
- Read `events` after each step or transition. Each successful operation replaces this list. Scene transitions report old despawns in ID order and exit at the outgoing tick, followed by enter and ordered spawns at tick zero. The game owns any longer event history.
