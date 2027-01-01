# Visual level editor

For a native window, group editing, saved layouts and 10,000 objects, open [Larch Valley](desktop-editor.md). This guide covers the small terrain and lighting workshop.

[Editor](../engine/studio.blood) · [Panels and drawing](../engine/studio_panels.blood) · [Example](../examples/consumer/prism/builder.blood) · [Check](../bench/builder.blood)

`rakt.studio` lets you build a level with a mouse and a keyboard. Objects go through the same operations as the [typed workshop](workshop.md), so both make the same level.

![A hut with a lamp, a hollow, a mound and crates in the editor, the empty start, and the level while it plays](evidence/editor.png)

Everything in the large picture was built by pointer and keys, starting from the picture at the lower left. This is a CPU view.

## Use it

| To | Do |
| --- | --- |
| Add an object | Press it under **Add**. It lands in the middle of the view. |
| Select | Press an object, or its row under **Level** |
| Move | Drag an arrow, or the yellow square to slide it over the ground |
| Turn or resize | Choose **Turn** or **Size**, then drag the ring or the handle |
| Set exact numbers | Press a number, type and accept, or use - and + |
| Put an object inside another | Drag its row onto the other row. It stays where it is in the world. |
| Shape the ground and plant grass | Choose **Dig**, **Raise** or **Plant** and drag |
| Light | Choose **Lamp** and press the ground. Change its color and power at the right. |
| Change a material | Select an object and press a color. It changes every object of that kind. |
| Change the look | Press the sky, then set light, warmth and haze |
| Look around | Drag where nothing is, or call `fly` for keys and the wheel |
| Try the level | **Play**, **Pause** and **Stop**. Play never changes what you built. |

**Snap** rounds places to half a metre, heights to a quarter, turns to 15 degrees and sizes to a tenth. One drag is one undo step, whatever it changed.

## Picking objects and lamps

Use `rakt.studio.pick_hit(studio,x,y)` for a window position after calling
`picture`. A hit carries the original 64-bit ID in either `object` or `lamp`.
The other field is zero. Both are zero over the background or outside
the view. Opening another saved scene clears the hit table until the
next picture. The pointer and the selection outline use this same table.

The older `pick` returns a number for callers that expect object IDs below
100,000 and lamp IDs plus 100,000. It returns zero for an object that
would look like a lamp or a lamp whose sum would overflow. Use `pick_hit`
to distinguish object 100001 from lamp 1 and object 4294967297 from
object 1. The render target still uses one 32-bit index per pixel. Each
drawn object or lamp adds two 64-bit identifiers to the frame table.

## Put it in a game

1. `open` a `Studio` with the game's assets and some ground.
2. Pass input to `press`, `drag_to`, `release`, `type_text`, `enter` and `fly`.
3. Each frame, call `paint_window` and `picture`. The window is one interface sheet from [menus](menus.md), with the level as picture 1.
4. While it plays, call `advance` with the game's own rule for moving objects.
5. When `wants_save` is set, store the text from `write` and clear it. `read` opens it again and refuses damaged files.

## Check it

The **Visual level editor** row in the [shared suite](benchmarks.md) builds the pictured level by sending pointer and key events to window positions. In an exported SDK:

```sh
blood run buildcheck.main --release
```

| Measured | Result |
| --- | ---: |
| Input | 59 clicks, 11 drags, 105 keys |
| Level | 9 objects, 146 plants, 1 lamp, 57 undo steps |
| Undo to the empty level, then redo | both exact |
| Saved, 14,836 bytes, and reopened | the same level |
| The same 60 object operations without a window | the same level |
| 60 played frames against the typed editor | 60 the same |
| Pressing five objects in the view | 5 right |
| From an input to the finished change, p50 / p95 / worst | 0.01 / 2.0 / 2.2 ms |
| One step of digging, p95 | 2.9 ms |
| Undo of a dig, worst | 12 ms |
| Panels, p95 | 0.6 ms |
| CPU picture of the level, 960×540, p95 | 13 ms |

Times are from one core of a shared Linux x86-64 virtual machine.

## Limits of the small workshop

- It is not connected to a Mac window yet, and Metal does not draw its view. Input here is simulated.
- One object can be selected at a time.
- Objects appear as boxes in the editor's own view.
- A level holds 128 objects of up to 64 kinds, and 256 object operations in its history, like the typed editor.
- Terrain comes from one height map. Assets are chosen by the game, not imported from the editor.
