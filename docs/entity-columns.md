# Move 100,000 entities

[Table and motion](../engine/entity_columns.blood) · [Typed components](../engine/entity_fields.blood) · [Snow demo](../examples/consumer/snowcheck/main.blood) · [Shared check](../bench/columns.blood)

[![Snow above the stream at sunrise](evidence/entity-snow.png)](evidence/entity-snow.mp4)

[Watch 12 seconds of snowfall](evidence/entity-snow.mp4) · [1,024-entity control](evidence/entity-control.png) · [100,000 entities](evidence/entity-snow.png)

The game changes the wind every tick. Each flake has a handle, local position, velocity, cell, component mask and a typed record for size, phase and light. Every 53rd flake moves relative to another flake. Its parent turns it half a rotation around X and scales the three axes by 2, 1 and 0.5.

## Budget

The first target for [#274](https://github.com/notakshayp/rakt/issues/274) is a MacBook Air class machine. Budget 4 ms at the 95th percentile to advance 100,000 active entities on four workers. Warm up for 12 ticks, then measure 120 ticks. Count the whole motion call, including dispatch, bounds checks, parent propagation and publication. Report the typed light update and the two systems combined as well. Require zero new heap allocations and zero managed buffer copies in both steady updates.

Allow 64 MiB total buffer capacity for the table and the light column, including both publication buffers, the spare rates and every lookup list. Measure the peak memory of the process separately, including the reference state and trace. Linux measurements do not certify Mac performance.

## Run it

With Blood 0.0.19 in a committed checkout, run `blood run rakt.bench` and find **Entity columns** in the [shared report](benchmarks.md). To run the independent package by itself, export a fresh SDK and build once.

```sh
stage=$(mktemp -d)
git archive HEAD examples/consumer | tar -xf - -C "$stage"
root="$stage/examples/consumer"
git archive HEAD LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal | tar -xf - -C "$root/kit"
cd "$root"
blood build snowcheck.main --release -o snow-check
./snow-check reference
BLOOD_THREADS=1 ./snow-check verify
for n in 1 2 4 8; do
  BLOOD_THREADS=$n ./snow-check width
  BLOOD_THREADS=$n ./snow-check
done
BLOOD_THREADS=4 ./snow-check still
```

Each requested pool size starts a fresh process. The shared check starts a second process with the same worker setting and compares its runtime width with the timing result. It also checks the minimum payload for 100,000 rows, 1,886 edges and two buffers of light samples before applying the combined 64 MiB limit. The task pool can be smaller than requested. `./snow-check verify` checks the engine trace against an independent calculation without reading the clock. Its `timed` field is false and all timing fields are zero.

### Check the result

The timed route keeps velocities constant and takes a 1/32 second step. This makes it possible to check the positions independently with just addition and division. A separate calculation applies the known parent scale and rotation. A second system updates the light field using the new world height.

- On all 132 ticks, check every local position, world position and velocity to the bit. Check the complete ordered list of changed handles, the motion stamp, and every light sample and stamp. The route checks 13,200,000 rows, including 1,886 children per tick.
- At the first measured tick, deliberately offset the last child's expected world Z by 0.125 m. The same comparison must detect that one difference. It leaves the real trace untouched.
- Hash the handle ID, local and world positions and light of every row at every tick. The shared suite runs `./snow-check reference` once before the timed runs. It requires that calculation and each pool's trace to match the expected digest below.
- Separately load both original [Switchyard levels](../examples/consumer/prism/switchyard.json) and match all seven handles and world positions, including the follow camera.
- Measure wall time with the clock around each update. Report nearest-rank percentiles in nanoseconds. Input construction, the independent calculation, hashing, file I/O and drawing are outside these intervals. Read Blood's per-thread heap and managed-copy counters on the caller and inside each worker. The caller may run part of the work, so keep both observations separate.

The reference starts from the same seeded rows. It computes each local position directly as `initial + velocity × tick / 32`, reconstructs the parent transform and calculates light from the tick and height. These binary fractions stay exact for all 132 ticks. The reference uses its own byte writer and never runs the table or light systems. Each row contributes 64 little-endian bytes in ID order. The BLAKE3 digest covers all 844,800,000 bytes.

```text
e82626544196ca777b07a55c63be157bd631bd187c99764d9b305d4336c538ca
```

For a negative control, add one to the light written to the engine trace at tick 14, row index 2048, after the value checks. This changes the digest to `a141de1e…5a8` while all 13.2 million row comparisons still pass. The standalone verifier reports `ok: false` and exits 1. The [benchmark test](../bench/columns.blood) also rejects this digest, a non-hex string of the correct length and a one-digit error.

### Check a dense hierarchy

The **Dense entity hierarchy** row uses the same step, light rule, 4 ms motion p95 target, measurement window and memory ceiling. Here all 100,000 objects form one 17-level binary tree. There are 99,999 parent links. Children have lower IDs than parents. Each local frame maps a displacement $(x,y,z)$ to $(z,2x,y/2)$. The rotation and unequal scales cancel after three levels.

From the exported package above, run

```sh
./snow-check dense-reference
BLOOD_THREADS=1 ./snow-check dense-verify
for n in 1 2 4 8; do
  BLOOD_THREADS=$n ./snow-check dense
done
```

The [independent reference](../examples/consumer/snowcheck/dense.blood) starts at the root and adds each transformed local position at the requested tick. The verifier walks from each leaf or branch to the root once to derive its initial position and velocity. It checks every row of every tick, including the motion and field stamps. Both calculations are exact for these binary fractions. The digest of the 132 ordered frames is

```text
c8e20a90c67dce7d56de0cbcb1dea27384103d1c729e07e33ec2ebba0e2f206a
```

After timing, turn the root, move it to cell 700 and restore both values. The leaf at the other end must follow the known permutation and return to its original position. The game checks both cell queries against the existing light column, 200,000 changes across the two edits, and zero heap allocations and managed copies during each edit. The optional pose buffer is included in the 64 MiB limit.

### Release result

The target machine is a MacBook Air. These measurements are from an isolated Linux x86-64 run on AMD EPYC 9V45, with 16 GiB of memory, five visible logical CPUs and a quota of four. Blood 0.0.19 built the exported consumer at `42f0e7a`. Run each pool size separately using the commands above.

The second number is the pool width reported by the runtime. The test does not count how many distinct threads executed each update.

| Requested / reported pool width | Motion p50 | Motion p95 | Slowest motion | Field p95 | Combined p95 | Process peak |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 / 1 | 654,959 ns | 897,802 ns | 2,317,284 ns | 1,008,214 ns | 1,800,511 ns | 80.84 MiB |
| 2 / 2 | 479,087 ns | 835,377 ns | 2,172,795 ns | 952,514 ns | 1,863,656 ns | 80.87 MiB |
| 4 / 4 | 336,290 ns | 527,731 ns | 2,334,771 ns | 596,474 ns | 1,070,624 ns | 80.84 MiB |
| 8 / 5 | 326,556 ns | 592,369 ns | 12,640,075 ns | 1,207,431 ns | 1,740,130 ns | 80.86 MiB |

All four widths produced the same digest across 13.2 million checked rows each. Each run recorded zero allocations and zero managed copies on the caller and workers over 120 measured ticks after 12 warm-ups. The four-worker combined p95 was 1.071 ms. At the widest pool one motion update took 12.640 ms. The earlier run at `d046fad` measured 2.412 ms for the four-worker combined p95. The runs were made separately on a virtual machine, so the difference does not establish a speedup.

### Capture the film

```sh
BLOOD_THREADS=4 ./snow-check film
ffmpeg -framerate 24 -start_number 1 -i snow-results/snow-%d.png -frames:v 288 \
  -map_metadata -1 -c:v libx264 -preset slow -threads 2 -crf 22 -pix_fmt yuv420p \
  -movflags +faststart -an entity-snow.mp4
```

This CPU scene renders offline. The camera sits at (0, 3.8, 0) metres and looks toward +Z, with a 1,010 px lens at 1280 × 720, a shifted horizon at row 393, a 23 m focus distance and a 1/120 second exposure. The mountains, trees, cabin, river and lighting are original procedural Blood work. The scene reuses a fixed depth image of the land, updates water and chimney smoke and projects the engine's moving snow through the same camera on every frame. No imported assets or audio are used.

`still` and `film` both produce `snow-results/before.png` and `after.png` at tick 144, six seconds in. The control uses the same table with the old level capacity of 1,024. It is a new capacity comparison. The two runs check the first 1,024 positions, light values and light stamps on every tick. One and four workers produced identical PNG bytes in the Linux run.

```text
tick 144: flakes touching the image 129 / 13157
```

These counts include only flakes that changed a pixel after view clipping, depth testing and rounding. All 100,000 rows advance even when they are out of view.

## Use it in a game

Importing a world copies the current tick and poses. Past events stay with the original world. The new table starts with cleared change stamps.

1. Load a [small existing level](entities.md) and call `rakt.entities.from_world`, or supply `TableSnapshot` to `table` directly. Version 1 accepts up to 262,144 rows with unique positive 64-bit IDs. Preserve the level, epoch and serial when resuming the same entities. Issue a new serial on reuse and a new epoch on a new level. Handles are scoped to one game world.
2. Each `Row` supplies a `Member`, `Pose3` and local velocity in metres per second. Use a unit quaternion for orientation and positive scale on each axis. `world_frame` returns the three transformed axes and origin. This preserves the shear of a rotated child below an unevenly scaled parent. A rig follows its target. Missing references and cycles fail the load.
3. Call `row_handle` for an ID or `row_at` for a checked row in ascending ID order. `position_at` reads just the world position. Keep row numbers only for this table. Use `select_rows` with required and excluded masks, a direct parent, a cell key or a strictly newer tick. Parent 0 selects roots. Pass a reusable result vector with room for the whole table.
4. Give `advance_rows` a filter and a step in (0, 1] seconds. Children inherit motion even outside the filter. To steer, use `steer_rows` with velocity changes in strictly increasing handle ID order. Every row advances and unmentioned velocities persist. A stale handle, bad step, non-finite input or out-of-range child rejects the entire motion tick. A successful call publishes the new buffers by swapping their roles.
5. Define one copyable record per extra component. Implement `Field.valid_field` for input and result checks, and `Rule.apply_row` for the game rule. Return `None` to cancel the column update. Use `column` with one value for each ascending ID and a distinct resource number of at least 2. A rule reads the handle, world position, previous component and immutable inputs. A failed rule leaves the whole column and its revision unchanged.
6. Use `motion_job` and `field_job` with [the crew planner](frame-crew.md). Resource 0 is the layout and 1 is current motion. A field job reads both and writes its own column. Declare additional dependencies if a rule reads other data. The example checks that motion precedes light, then runs each system across disjoint blocks of 2,048 rows. The engine resolves parent links in precomputed order after the workers finish.
7. Use `select_field` with `since` from `field_revision` for component changes. This clock is independent of `row_tick`. For a save or peer copy, take `table_snapshot` and `field_snapshot(t,c)` at the same boundary. A field from another level, epoch or set of handles returns `.None`. Rebuild a detached table and use `restore_field` on each field. It checks the table tick, level, epoch, count, every handle, every stamp and the component validator. Publish the restored game after all its parts pass.

### Change a pose or cell at runtime

For repeated edits, keep a [pose buffer](../engine/entity_poses.blood) with the table. It holds three axes per entity and costs 7,200,000 bytes for 100,000 rows. Games that only integrate velocities can omit it.

```blood
let scratch = rakt.entities.pose_buffer(t)
let root = rakt.entities.row_at(t,0) ?? return false
let edit = rakt.entities.PoseEdit {handle:root.key.handle,local:root.local,cell:.Some(700)}
edit.local.rotation = .{x:0.5,y:0.5,z:0.5,w:0.5}
edit.local.scale = .{x:2.0,y:0.5,z:1.0}
if !rakt.entities.pose_rows(mut t,[edit],mut scratch) { return false }
```

Supply a nonempty batch in strictly increasing handle ID order. Omitting the cell preserves the previous assignment. The operation takes one tick, preserves velocities and component bindings, and updates descendants in parent order. It stamps an inherited change even if only the axes changed. Repeating identical edits advances the tick without emitting new events. An invalid local pose, world frame, handle, cell, order or buffer size leaves the table unchanged. Reuse the same buffer after a rejection.

Give this operation its own tick. Declare `pose_job()` when planning it against readers of the layout or motion. The serial edit visits the rows and links, and sorts the cell index only when an assignment changes. The 4 ms target covers the motion update. The turn and regroup checks run separately.

### Copy a field with its table

Version 2 of the typed field packet includes the table tick at capture.
An unchanged field at revision 0 can be saved at ticks 0 and 1. Each
copy restores with its own table. Swapping the tables fails even when
all handles and field values match. Motion and component clocks remain
independent. The check uses the whole 64-bit tick. It rejects the earlier
experimental packet without a tick. The level JSON and motion table
formats are unchanged.

Capture once all systems have published. A tick cannot distinguish
multiple edits within a tick or two histories at the same tick. Games
that keep alternative histories must also pair the saves by history.

### Read motion changes

`Row.changed` records the latest tick that changed a local pose, world frame, cell or local velocity. On that tick, `row_event` returns a `place` event for the handle. Look up `row_at` to read the current velocity.

For example, steering a moving parent to zero velocity leaves its position fixed and produces one `place` event. Its stationary children have no change. A rejected step preserves the tick and event. Repeating the stop on the next valid tick advances the clock and clears the event. A `since` query from before the first stop still finds the parent. Save each tick's events in the game if you need a history.

## Limits

- Adding, removing or reparenting entities requires a new table. [Cell](../engine/cells.blood) assignments are explicit. Moving a parent does not reassign its children to a different cell. The old JSON loader keeps its existing limits.
- Position and velocity components and transformed axes are bounded by 1 billion in magnitude. Axes must retain at least 10⁻¹² metres of length. The game owns its field validation, resource numbers and save schema. Rules must be deterministic and free of side effects. An update is atomic per system.
- Snapshots are complete data copies. Use the game's size and schema checks when decoding them. They do not change save slot limits or implement packet transport, deltas or prediction.
- No MacBook Air or physical graphics card was used. The timed route measures simulation. The film adds per-tick wind commands, smoke, ripples, depth testing and PNG writing. It gives no evidence of live frame rate.
