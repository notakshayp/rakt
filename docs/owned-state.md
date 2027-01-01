# Game data and engine state

Games choose settings and supply assets. The engine owns storage whose layout
depends on those choices. A chunk store, for example, has a list of layouts,
reusable slots, a serial number and totals. Only the store's namespace can
change these fields. A game publishes a checked layout, keeps the returned
handle and retires it through the public API.

```blood
let store = rakt.spatial.chunk_store()
let layout = rakt.spatial.chunk_layout(mesh) ?? return false
let .Ok(h) = rakt.spatial.commit_chunk(mut store,layout,.None) else { return false }
if rakt.spatial.chunk_stats(store).live != 1 { return false }
return rakt.spatial.retire_chunk(mut store,h)
```

## Moving an existing game

The old empty literals and direct writes to engine state are source-breaking
changes. Use the following calls for fresh state, including in field defaults.
For example, a field can be declared as
`world:rakt.physics.World = rakt.physics.world()`.

| Type, relative to `rakt` | Constructor |
| --- | --- |
| `acoustics.Geometry` | `rakt.acoustics.empty_geometry()` |
| `editor.Project` | `rakt.editor.project()` |
| `entities.World` | `rakt.entities.world()` |
| `input.Map` | `rakt.input.input_map()` |
| `lighting.Scene` | `rakt.lighting.scene()` |
| `live.Access` | `rakt.live.access()` |
| `look.History` | `rakt.look.no_history()` |
| `physics.World` | `rakt.physics.world()` |
| `spatial.ChunkStore` | `rakt.spatial.chunk_store()` |
| `variants.MissLog` | `rakt.variants.miss_log()` |

Build images with `rakt.spatial.atlas_mips`. For an already cooked image,
`rakt.spatial.packed_atlas` consumes the islands, levels and bytes together.
It returns `None` unless the offsets, storage, dimensions and layout agree.
This validation happens on import. Texture sampling keeps its existing
checks. The asset bank's color decoder uses the same constructor.

Blood 0.0.19 enforces `priv` at compile time. A game can read fields such
as the size of a navigation grid. It cannot assemble that grid by hand or
change one of those fields. Use public queries and commands where available.
Game-authored inputs such as scenes, pixel data, settings and animation
poses still support updates. Some older APIs also support edits to a
requested shape. They keep private storage and compare the request to a
private copy of its original dimensions. Keep those runtime checks.

For an animation player, the editable pose must still match the number
of joints in the compiled rig. Use a separate pose when drawing a model
with fewer joints. If you replace the active pose with one of a different
size, `advance_into` empties its marker output and returns `.None` without
moving the player. Restore the matching pose to resume the same tick.

For entity poses, reserve working space with `rakt.entities.pose_buffer(table)`.
For animation rule traces, use `rakt.motion.trace_for(chart)` in place of
`news_for(chart)`. Only the engine changes the decision buffer and its
recording mode. The markers used by game replays remain editable. Picture
worker allocation counters are readable after each pass.

The desktop editor owns the document, the working image and its save
journal. Use `rakt.editor.author`, `rakt.studio.desktop`, `rakt.studio.application`
and `rakt.studio.journal`. Editing commands keep undo history, cached poses,
dirty state and the saved generation in sync.

Use `rakt.gltf.import_finishes` for the scene and its material extensions.
Keep the shadow bins from `rakt.lamps.shadow_tile` and `rakt.lamps.sun_tile`
together. Obtain upload tickets from `rakt.residency.transfers_into`.
A game can read those results, including their buffers, while the engine
controls their layout and lifetime.

Create a paged shadow atlas with `rakt.sunpages.create`. Read the allocation
size with `page_bytes` and take read-only views with `depth`, `jobs` and
`indices`. Only `rakt.sunpages` can change the limits, slots, page table
and backing storage. This keeps their lifetimes aligned across updates.

Use `rakt.render.playback` to bind a render plan to its decoded pixels.
The adapter can fill `raw` and update the device counters. The engine
checks the readback length against the plan before decoding. Only the
engine can replace the plan or resize the decoded image.

## Reproduction

Use Blood 0.0.19. Run `blood test` at the root for the seeded construction
test. It exercises fog, upscaling, bounced light, hair and decals for 256
rounds. The test checks derived storage sizes, moves a grid one cell and
releases the source lists after construction. The color test decodes a
cooked red texel and checks the returned sample.

In a fresh checkout, export the SDK and run the [consumer](../examples/consumer/ownercheck/main.blood).

```sh
cp -R LICENSE engine examples/consumer/kit/
mkdir -p examples/consumer/kit/platform
cp platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal examples/consumer/kit/platform/
cd examples/consumer
blood check
blood run ownercheck.main --release
```

The CPU reference uses seed 213 and starts 256 independent sessions. The
game edits a scene, advances a simulation separately, transfers a gamepad
action, retires and reuses a mesh slot, logs shader misses, draws a pixel,
checks direct sound travel time and reuses shadow pages over two frames.
The redraw count includes the page checks. A separate 256-tick animation
varies the sampling interval and evaluates a smaller rig just before tick
97. The player must resume without losing a tick or sending a duplicate
event. Its only marker must arrive at tick 97, and its root must move
one metre per tick. Expect the report below.

```json
{"ok":true,"seed":213,"placed":256,"connected":256,"drawn":256,"heard":256,"advanced":256,"colors":2070696188}
```

The shared [benchmark suite](benchmarks.md) also compiles a small external
package twice. Its first source reads state, constructs a lamp atlas through
the public API, edits an input setting and fills adapter data. The second
attempts to build the atlas by hand and to write 888 fields on 149 types.
The [field list](../bench/owned_fields.blood) includes all 885 fields newly
protected here and three earlier contracts for page delivery, picture
history and surface graphs. A name with `[]` checks an in-place vector
operation. The compiler must identify every field and caller. A missing,
duplicate or unrelated diagnostic fails the check. Neither source runs.

## Comparing CPU costs

On an idle host, run the following command from the repository root.

```sh
blood run rakt.compare -- 48117d597c974677a446f547f9ac11f2f3bafd99
```

The suite uses full link-time optimization. It alternates
two release builds for 12 pairs across each of 11 paths, checking work,
allocations and timing. This measures the new pose length check and any
effects of the constructor changes together. For a separate check on
code generation, use `blood build prism.hotpaths --release --emit ir -o hot.ll`
in each exported workspace. Compare function bodies by name, grouping
specializations and resolving branch-weight references. Omit compiler
symbol hashes and linkage. Retain types, offsets, operands and instructions.

To isolate the cost of visibility alone, make two fresh exports of this
revision. In one, replace just the new field modifiers from the diff against
that base with spaces of the same length. Leave the constructors and call
sites identical. Build `blood build prism.hotpaths --release -o hot` in both
exports and use `cmp` on the executables. This measures whether the field
checks add any instructions, independent of timing noise. Repeat with
`--lto full` in both builds to check the profile used by the suite.

These are deterministic checks on specific public contracts. They do not
exercise every argument to every public call. No graphics device is needed.
