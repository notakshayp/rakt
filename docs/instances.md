# Indexed instances

[Grove](../examples/instances/grove/forest.blood) shares three indexed tree meshes across a field of different transforms and materials. The camera, water reflection and reverse-facing light each select their own IDs and detail tiers. The game supplies placement rules, colors, views and geometry.

## Store and edit

1. Create a [`rakt.instances.Pool`](../engine/instance_buffer.blood) with `open_pool(capacity)`. The accepted range is 1 to 1,000,000. IDs are unique nonzero u64 values. An insertion beyond the limit returns `instance_overflow`, increments `stats(pool).overflow` and preserves existing entries.
2. Use `insert`, `update` and `remove` with stable IDs. Removing a record can move the last slot into the hole. Hold IDs between frames. Resolve a slot only within the selection revision that produced it.
3. Each instance has a position in metres, a yaw angle in radians, a uniform scale given by `radius` and a material word. All three meshes must fit the unit sphere. The packed center and radius use 1/256 m increments, with position components within ±512 m and radius from 1/256 through 64 m. The example interprets the material as RGB and the low byte of each vertex's surface word as brightness.
4. `changes(pool,false)` returns contiguous dirty spans and 48 bytes per changed slot. These bytes carry quantized bounds, rotation and scale, both ID halves and material. Pass `true` for a full snapshot. After successful submission call `acknowledge(mut pool,revision)`. A stale acknowledgment fails and leaves edits pending.

## Select a view

Call [`prepare`](../engine/instance_selection.blood) with a `rakt.spatial.ChunkView` and medium and fine diameter thresholds. Use `select` to get three lists of slot and ID pairs and `direct` to encode the 16-byte members. The software path consumes these actual bytes through [`raster`](../engine/instance_raster.blood). Pass the current pool snapshot and a matching selection. The diagnostic raster supports integral multiples of 320 × 180 up to 1920 × 1080. It clips individual triangles against the near plane. Reflection and far-plane clipping are at instance granularity on the CPU.

The [scene view contract](../engine/scene_passes.blood) supplies the three lenses. Visibility conservatively tests the axis-aligned cube of each instance against the [chunk frustum](visibility.md#resident-chunks). Normals are quantized to 1,024 steps and the plane offset expands outwards by a bound on the rounding error. The fixed-point representation makes CPU and compute decisions reproducible. Plane origins share the position limit. Projected diameter uses rounded focal pixels over axial depth. Near crossings use the finest tier. Grove sets thresholds of 4 and 20 pixels. Each view starts independently, without hysteresis.

## Reproduce

Use Blood 0.0.19 and run `blood run rakt.bench` from the committed checkout. The **Instance sweep** row includes the three CPU reports. To reproduce the separate game export run the following commands.

```sh
set -e
stage=$(mktemp -d)
git archive HEAD examples/instances examples/consumer/kit | tar -xf - -C "$stage"
game="$stage/examples/instances"
cp -R "$stage/examples/consumer/kit" "$game/kit"
git archive HEAD LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal | tar -xf - -C "$game/kit"
cd "$game"
blood check
blood test
blood build grove.route -o grove-cpu
for n in 1 1000 100000; do ./grove-cpu "$n"; done
```

Each run uses a fresh process and 36 frames. The game checks every selected stable ID and tier against independent floating-point box intersections for all three views before and after edits. Frame 18 changes slots 0, 1 and the last slot where present. It compares the patched buffer against a full rebuild. A camera move alone must leave every row clean. CPU p95 uses nearest rank and includes view preparation, visibility, membership packing, rasterization and the edit frame. The verification walk, rebuild and PNG writes are outside that timer. The draw counts describe direct and unbatched submission lists. CPU upload sizes are the actual packed payload lengths.

## Portable results

[Linux x86-64 run](https://github.com/notakshayp/rakt/actions/runs/51528065447/job/159247490828) at `e3eb420`, with [full CPU measurements](evidence/grove.json). Visible counts are camera, reflection and light, unchanged after the edits. The draw and membership payload totals span all 36 frames per size. Geometry added 1,800 bytes once per process. Each size rejected one attempted insertion beyond the configured capacity.

| Instances | Visible per view | Batched / individual draws | Initial / edit bytes | Member bytes | Selection p95 (ms) | Frame p95 (ms) | Peak RSS (bytes) |
| ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 1 / 1 / 0 | 24 / 24 | 48 / 48 | 384 | 0.0017 | 0.206 | 4,751,360 |
| 1,000 | 249 / 221 / 262 | 108 / 8,784 | 48,000 / 144 | 140,544 | 0.0159 | 0.282 | 4,882,432 |
| 100,000 | 25,222 / 22,411 / 25,580 | 108 / 878,556 | 4,800,000 / 144 | 14,056,896 | 1.011 | 8.242 | 23,822,336 |

These 320 × 180 CPU images capture the camera just after the edits. The foreground tree shifts right and turns coral.

| 1 | 1,000 | 100,000 |
| --- | --- | --- |
| ![One tree](evidence/grove-1.png) | ![Sparse forest](evidence/grove-1000.png) | ![Dense forest](evidence/grove-100000.png) |
