# World inspector

Use the [Workshop](workshop.md) project with one trusted host and up to 32 logical clients. [Live access](../engine/live.blood) is part of the standalone SDK. The [JSON and MCP adapters](../agent/tools.blood) attach it to a local session. Clients start as observers. Reading, previewing a change and requesting a checkpoint do not reserve the writer or advance a clock.

## Diagnose a missing marker

Run `blood run rakt.bench` with Blood 0.0.19, or [export Prism](entities.md) into a fresh directory and run the following commands from its workspace.

```sh
blood build prism.observer -o observer
./observer prism/courier.json
```

A trail marker belongs at X 2. Its prefab places it at X 14. The first camera cannot see it, while the opposite viewpoint can. Look at the four observations printed by [the game](../examples/consumer/prism/observer.blood).

- Inspect entity 7. Its prefab 70 was defined by action 1 and placed by action 2. The override list uses one-based action indices in the current authored history. The effective pose includes inherited transforms. A seek reads the selected frame.
- Compare the active streaming cell, material 3 and its resolved coefficients, physics body 7, the courier clip sample, and the ID-buffer counts in passes 11 and 12. Visibility is measured after rasterization. A zero count alone does not distinguish occlusion from a position outside the view.
- Preview and commit a per-instance transform. The marker moves from cell 1 to cell 0. Undo and redo the edit. Drop the connection while holding input and claim control from a second client. Reconnect with a new handle and accept an explicit handoff.
- Rewind from the original durable slot, apply the same repair and check both pairs of images in `prism-results/observer`. The defect and the fix must differ. Each pair of repeated captures must be byte-identical. Finally record a pose and seek both ends of the take.

The route creates slot 1 in a fresh test folder. Its edit time covers the first committed transform only. The shared suite validates the four sets of engine observations and checks that the held mask returned to zero.

## Issue commands

Run `./rakt session --json` with the following JSON lines. For MCP, pass the same name and arguments inside `tools/call` after initialization. Compare the CLI result with `result.structuredContent`. The root tests pass both transports through the same edit, inspection, handoff and disconnect.

```jsonl
{"name":"world_status","arguments":{}}
{"name":"world_control","arguments":{"expected_revision":0,"request_id":"join","command":{"op":"join"}}}
{"name":"world_control","arguments":{"expected_revision":1,"request_id":"claim","command":{"op":"claim","client":1}}}
{"name":"world_control","arguments":{"expected_revision":2,"request_id":"prefab","command":{"op":"edit","client":1,"change":{"kind":"prefab","id":70,"components":1,"value":3,"pose":{"x":14,"y":1,"z":4,"scale":1,"yaw":0}}}}}
{"name":"world_control","arguments":{"expected_revision":3,"request_id":"place","command":{"op":"edit","client":1,"change":{"kind":"place","id":7,"related":70}}}}
{"name":"world_inspect","arguments":{"entity":7}}
{"name":"world_checkpoint","arguments":{}}
{"name":"level_preview","arguments":{"change":{"kind":"transform","id":7,"pose":{"x":2,"y":1,"z":4,"scale":1,"yaw":0}}}}
{"name":"world_control","arguments":{"expected_revision":4,"request_id":"fix","command":{"op":"edit","client":1,"change":{"kind":"transform","id":7,"pose":{"x":2,"y":1,"z":4,"scale":1,"yaw":0}}}}}
```

Use a fresh request ID and the returned session revision on each write. The session revision includes connection changes. The project revision counts editor operations and guards publication. An immediate identical retry returns the cached answer. Once the first observer joins, `level_edit` refuses direct writes. Send editor changes including undo, redo, play, seek, record and stop through the writer.

| Command | Arguments beyond op | Effect |
| --- | --- | --- |
| join | None | Allocate a fresh observer handle |
| claim | client | Acquire an idle writer |
| handoff | client, target | Clear held input and transfer to a connected observer or release to zero |
| input | client, mask | Replace the 16-bit input mask consumed by the game |
| leave | client | Retire the handle and release any owned input |
| edit | client, change | Apply one shared editor operation |
| rewind | client, snapshot | Validate and restore a checkpoint with a new revision |

## Integrate a game

Keep one Access and Project per session. After rendering, call `rakt.live.publish` with the project revision, entity, material, active cell, optional body and animation sample and up to 16 unique views. Use `cell` and `visible` to sample the streaming world and per-pass object buffers. Call `inspect` to read the result. Changes invalidate prior observations. The root session without a game publisher reports null frame_data. No remote operation can supply fake samples.

Save the snapshot string returned by `world_checkpoint` in the trusted client. Rewind accepts up to 28 KiB of raw history, allowing for JSON escaping. Larger native projects use generation-checked `rakt.editor.commit` and `open_slot`. Restore preserves the authored log and recording, clears held input and starts stopped. Use play and seek to resume inspection. Checkpoints exclude ephemeral frame observations, device state and connections.

The host owns the transport. Client numbers are local routing handles. A trusted multiplexer binds them to its connections and calls `disconnect` on EOF or timeout. There is no network listener or identity service. Rejoining a running host issues a new observer handle. Restarting a process requires a saved checkpoint.
