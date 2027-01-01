# Edit Larch Valley

Open a 10,000-object level, select the mill and inn together, and move them as one undo step. The standalone game supplies the village, preview meshes, font and save directory. The [editor](../engine/desktop.blood) owns selection, history, layout, rendering, input and [recovery](../engine/desktop_save.blood).

![Larch Valley with the windmill selected, object list, inspector and asset shelf](evidence/desktop-editor.png)

## Open a window

Use Blood 0.0.19 and [export the game and SDK](entities.md#play-and-inspect) through the `cd "$root"` step. Run the following commands from that exported consumer directory. The two hosts use the same public [application API](../engine/desktop_app.blood).

| Host | Command | Requirements |
| --- | --- | --- |
| MacBook Air class | `blood run deskmetal.main --release` | Apple silicon, foreground AppKit session and Metal. The host uploads the CPU image to a BGRA8 drawable. |
| Linux | `blood run deskx.main --release` | Little-endian LP64, X11 with a 24-bit TrueColor visual, Xlib development files and at least 640 × 480. The host copies the CPU image into an XImage. |
| CPU reference | `blood run deskcheck.main --release` | No window. Writes `prism-results/desk-tests/desk.png` and `layout.png` and prints a JSON report. |

## Try a group edit

1. Click the mill. Shift-click the second row in the outliner. Both objects get yellow outlines.
2. Press the right arrow to move both by 25 cm. Press **Z** to undo. Press **Y** to redo.
3. Drag the Inspector header to the left edge. Drag its **=** handle down to give it a larger share. Drag the library header into the scene to float it.
4. Shift-click layout **2** to store this arrangement. Click **1**, then **2**, to switch back and forth.
5. Press **G**, type `maple` and press Enter to select every red maple. Press **F** to frame the first match.

![A filtered outliner above the inspector with a floating library](evidence/desktop-layout.png)

The bottom bar explains each control under the pointer. The wheel scrolls the panel under it. A drag commits once on release. Escape cancels the gesture or text entry.

| Action | Control |
| --- | --- |
| Select | **1** then click a visible mesh or drag a rectangle over object origins. Shift toggles a single hit or adds a group. Ctrl A selects all. Escape clears. |
| Select by type | **T** from a selection, Shift-click a library item or search for **Select type**. |
| Search | **/** filters the outliner by name or ID. An empty filter resets it. **G** selects matches across the whole document. Name matching ignores ASCII case. |
| Transform | **2** moves on the ground plane, **3** rotates, **4** scales. Left/right arrows step the active tool. Up/down move in Z, Shift-up/down in Y. Numeric inspector fields edit the first selected object's local transform. |
| Build | Click a thumbnail to place at the camera target. **B** duplicates, **P** sets the parent ID (0 means root), Delete removes. |
| Camera | **WASD** pans, **Q/E** orbits, wheel or **+/-** zooms. **F** centres on the first selection in ID order. |
| Commands | **K** opens command search. Filter by typing, choose with arrows and run with Enter or click a row. |
| Panels | Drag to either side or the bottom to dock. Shared docks split automatically. **<>** cycles positions. **x** hides. **K** then **Show** brings back a hidden panel. |
| Save | Ctrl S or Command S saves immediately. **K** then **Restore** returns to the last checkpoint. |

## Data and recovery

The interactive host owns `prism-results/larch-valley`. Use one writer per project folder. It attempts an autosave after 500 ms of inactivity or five seconds of continuous changes, and flushes dirty state at close. Each write atomically replaces one of two alternating files. On startup the host chooses the highest valid generation in the correct slot. If both existing files are unreadable the host refuses to start a new project there. Preserve the originals before repairing the folder. Test commands use a separate directory.

Each file has a 32-byte little-endian header (versioned magic, generation, metadata size and count), up to 65,536 bytes of metadata, 80 bytes per object and an eight-byte BLAKE3 checksum. The checksum detects accidental damage. Readers independently check lengths, order, references, finite local and composed poses, cycles, layout bounds and asset definitions. A checkpoint includes local transforms, selection, asset data, the next ID, filters, camera and three layouts. Undo history starts empty on recovery. Changes after the last successful write can be lost.

Use `rakt.studio.from_studio` for the object layer of a [small project](level-editor.md), or `desktop` for a `rakt.entities.Level` and matching assets. `level` exports local transforms. `simulate` sends the objects to the dense simulation table. The existing terrain, painting and timeline tools keep their own formats. Levels with rigs, links or per-instance component-mask overrides are refused at this boundary. The checked-in small-level replay and 128-object API retain their original limits.

The document accepts up to 16,384 objects, 64 assets, 32 full undo steps and 32 printable ASCII bytes per name or search. IDs are nonzero 64-bit values. A child selected with an ancestor travels once. Deleting a parent preserves unselected children in world space. Coordinates are within ±1,000,000 metres, yaw within ±100,000 radians and uniform scale within 0.001–1,000. Camera zoom spans 0.25–8. The 1440 × 840 logical window keeps a 960 × 540 scene image, cropping it to fill the visible viewport. Floating panes stay inside the application. Each asset supplies up to 512 lit local triangles in asset order. Limits are 65,536 scenery triangles and 131,072 submitted object triangles per picture. A capped preview is identified in the status bar.

## Use the agent tools

[JSON and MCP](agent.md) operate on a private in-memory desktop in the host session. Open it once from the current authored object layer. Supply an asset for every prefab. The tool cannot name a project path or connect to a running native window. The window and agent use the same [typed orders](../engine/desktop_actions.blood). A mode, hover, unfinished drag or palette query is temporary input. Its completed command is the editable operation.

Pass these lines to `./rakt session --json` from the repository after the root build.

```jsonl
{"name":"studio_open","arguments":{"expected_revision":0,"request_id":"open","assets":[{"id":1,"name":"Birch","components":1,"value":7,"half":{"x":0.5,"y":1.5,"z":0.5},"ink":4247461}]}}
{"name":"studio_edit","arguments":{"expected_revision":1,"request_id":"grid","order":{"op":"Place","id":1,"pose":{"x":-50,"y":0,"z":-50,"yaw":0,"scale":1},"columns":100,"rows":100,"value":1}}}
{"name":"studio_preview","arguments":{"order":{"op":"Find","text":"10000","add":false}}}
{"name":"studio_inspect","arguments":{"page":312}}
```

The four replies show 0, 10,000, 1 and 10,000 selected objects. The preview keeps revision 2. Page 312 contains the last 16 objects. The inspector returns local rows and matching world transforms in pages of 32. Writes require `expected_revision` and `request_id`. The immediately repeated request is idempotent. The live writer and human ownership guards also apply.

Use `studio_preview` with `order` alone, then `studio_edit` with the same order and the two write fields. Enter only the fields listed for each `op`. A pose has `x,y,z,yaw,scale`. A panel is `Outliner`, `Inspector` or `Library`.

| Operation | Fields after `op` |
| --- | --- |
| `Choose`, `Type` | `id,add` for an object or prefab respectively |
| `Box` | `area` with top-left `x,y,w,h` in the 960 × 540 scene and `add` |
| `Find`, `Filter` | `text,add` for selection or `text,id` for filtering, with 0 for any type |
| `Place` | Prefab `id`, `pose`, `columns`, `rows`, `value` for spacing in metres (0.01–10,000). A grid is one step. |
| `Transform`, `Aim` | `pose` as world delta and scale multiplier, or camera target, yaw and zoom |
| `Local`, `Parent` | `id,pose` for one local transform or `id` for the selection's new parent |
| `Dock` | `panel,dock,x,y`. Use `Left`, `Right`, `Bottom`, `Float` or `Hidden`. Floating origin ranges are 0–1160 and 58–404. |
| `Split`, `Scroll` | `panel,value` for relative weight (0.6–1.6) or `panel,id` for first visible row |
| `Store`, `Recall` | `id` as a zero-based layout slot from 0 to 2 |
| `All`, `Clear`, `Focus`, `Duplicate`, `Erase`, `Undo`, `Redo`, `Save`, `Restore` | No further fields. The host save slot lives only in this session. |

## Measure it

The [shared suite](benchmarks.md) runs the [desktop checks](../bench/desktop.blood) with the existing editor row. Run `blood run rakt.bench -- --metal` on a visible Apple silicon Mac. The opening limit is three seconds through first CPU paint. The editing target is 16.67 ms at p95. The report records overruns, p50, p95 and maximum separately. A passing correctness row alone does not demonstrate that speed on a MacBook Air.

Two independent runs load a 10,000-object checkpoint, compare pointer and typed edits, hide all panels and require zero panel work. After two warm-up edits the game times 180 group moves including CPU redraw. Twelve pairs compare the retained view to a full rebuild pixel for pixel. Nine checks use a separate stable-order render for colour and picking, including moves off screen and through the near plane. The retained path caches scenery and stationary roots. It combines moving objects and children over the union of their old and new projected bounds. A change to a retained pose or camera rebuilds the layer.

The POSIX check launches the test process with `--stop-after-save`. That child sends **SIGKILL to itself** after generation 2 and one unflushed deletion. The parent requires the signal, launches `--recover` in a new process and compares all 10,000 objects and saved settings. Separate damaged copies test fallback and refusal. This fixture only uses `prism-results/desk-tests`.

Use `blood run deskmetal.main --release -- --probe` to read three drawables during 61 presentations. The Linux check uses `xvfb-run -a -s '-screen 0 1600x960x24' blood run deskx.main --release -- --probe`. It delivers 64 native events to its own window, checks 63 frames and reads four full window images back. Xvfb gives software window evidence. Physical input latency and display pacing require a device run.
