# Workshop

[Project history](../engine/editor.blood) · [Operations and save slots](../engine/editor_io.blood) · [Prism editor](../examples/consumer/prism/workshop.blood) · [CLI and MCP](../agent/tools.blood)

## Make a level

Export the [independent game and SDK](entities.md) into a fresh directory with Blood 0.0.19. Run `blood build prism.workshop -o workshop` and `./workshop`. This is a terminal editor. It prints a blank project followed by the authored hierarchy and effective properties after each input. Enter one line at a time.

```text
{"expected_revision":0,"change":{"kind":"prefab","id":7,"components":1,"value":2,"pose":{"x":-3,"y":0,"z":0,"yaw":0,"scale":1}}}
{"expected_revision":1,"change":{"kind":"place","id":10,"related":7}}
{"expected_revision":2,"change":{"kind":"place","id":11,"related":7}}
{"expected_revision":3,"change":{"kind":"parent","id":11,"related":10}}
{"expected_revision":4,"change":{"kind":"transform","id":11,"pose":{"x":1.5,"y":0,"z":2,"yaw":0,"scale":1}}}
{"expected_revision":5,"change":{"kind":"undo"}}
{"expected_revision":6,"change":{"kind":"redo"}}
{"expected_revision":7,"change":{"kind":"play"}}
{"expected_revision":8,"change":{"kind":"record","id":10,"pose":{"x":1,"y":0,"z":0,"yaw":0,"scale":1}}}
view
save
quit
```

Start the program again. Enter `open`, then `inspect`. The inspector shows the authored scene and a one-frame take. Use `play`, then `seek` with id 1 to revisit that frame. Use the current revision for each change. The `view` command writes the top-down plan and playhead to `prism-results/workshop/plan.png`. World X and Z are clipped to the panel. The list shows nine entities. The JSON inspector always includes the whole editable scene.

## Shared operations

The engine takes transforms relative to the parent, metres, yaw in radians, and positive uniform scale. A prefab operation defines or replaces the component mask, transform and integer property on one reusable asset. Place an instance by ID with the prefab in related. Use parent with related zero to unparent. Transform and value create overrides. Inherit clears both. Erase refuses to orphan other objects. Invalid cycles, repeated IDs and stale revisions leave the project unchanged.

Undo and redo move through the validated edit log. A new edit discards redo history. Play makes a fresh runtime world. Record appends one pose frame for an entity, or an empty tick for ID zero. Seeking reconstructs frames from the authored scene. Recording after a seek replaces the future. Stop discards the runtime world and keeps the take. Changing the scene clears its take. Save and open use a generation-checked [save slot](saves.md) in a trusted game folder. A fresh process cannot overwrite a previous project until it opens that generation.

The JSON CLI and MCP expose the same operations in an isolated in-memory editor. Use `level_inspect` with an empty object, `level_preview` with a change, and `level_edit` with change, the session's expected_revision and a fresh request_id. Try this line in `./rakt session --json`.

```json
{"name":"level_edit","arguments":{"expected_revision":0,"request_id":"p1","change":{"kind":"prefab","id":7,"components":1,"value":2,"pose":{"x":-3,"y":0,"z":0,"yaw":0,"scale":1}}}}
```

Read the effective scene under project_state. Preview uses a private copy. CLI and MCP cannot select a disk path. The independent terminal game owns persistence. Projects support 64 prefabs, 128 entities, 256 author operations, 512 recorded pose frames and a 384 KiB snapshot.

## Verify a round trip

Run `blood run rakt.bench` at a committed revision, or `./workshop write` then `./workshop read` in a clean export. The writer times construction through preview, including one prefab replacement, undo, redo and two rejected edits. The reader reopens a separate test slot and seeks every frame. Compare all 24 pairs of parent and child transforms, the effective property 48, the frame-12 plan image, the rewind at frame 4 and the reset to the authored scene. Save, image generation and playback are outside edit timing.

The comparison image uses the 24-frame test horizon and a fixed replay heading. The live editor shows the current revision and recorded length, both of which advance between capture and replay.
