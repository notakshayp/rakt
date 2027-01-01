# Indexed instances

[Grove](../examples/instances/grove/forest.blood) shares three indexed tree meshes across a field of different transforms and materials. The camera, water reflection and reverse-facing light each select their own IDs and detail tiers. The game supplies placement rules, colors, views and geometry.

## Store and edit

1. Create a [`rakt.instances.Pool`](../engine/instance_buffer.blood) with `open_pool(capacity)`. The accepted range is 1 to 1,000,000. IDs are unique nonzero u64 values. An insertion beyond the limit returns `instance_overflow`, increments `stats(pool).overflow` and preserves existing entries.
2. Use `insert`, `update` and `remove` with stable IDs. Removing a record can move the last slot into the hole. Hold IDs between frames. Resolve a slot only within the selection revision that produced it.
3. Each instance has a position in metres, a yaw angle in radians, a uniform scale given by `radius` and a material word. All three meshes must fit the unit sphere. The packed center and radius use 1/256 m increments, with position components within ±512 m and radius from 1/256 through 64 m. The example interprets the material as RGB and the low byte of each vertex's surface word as brightness.
4. `changes(pool,false)` returns contiguous dirty spans and 48 bytes per changed slot. These bytes carry quantized bounds, rotation and scale, both ID halves and material. Pass `true` for a full snapshot. After successful submission call `acknowledge(mut pool,revision)`. A stale acknowledgment fails and leaves edits pending. The Metal renderer performs its own acknowledgments.

## Select a view

Call [`prepare`](../engine/instance_selection.blood) with a `rakt.spatial.ChunkView` and medium and fine diameter thresholds. Use `select` to get three lists of slot and ID pairs and `direct` to encode the 16-byte members. The software path consumes these actual bytes through [`raster`](../engine/instance_raster.blood). Pass the current pool snapshot and a matching selection. The diagnostic raster supports integral multiples of 320 × 180 up to 1920 × 1080. It clips individual triangles against the near plane. Reflection and far-plane clipping are at instance granularity on the CPU.

For each selected row, `raster` checks the slot, tier and matching nonzero 64-bit ID before drawing. Invalid membership returns `instance_identity`. An out-of-range center or radius, a non-finite transform or a scale inconsistent with the culling radius returns `instance_transform`. For example, writing a float32 NaN at byte 16 of a selected row now fails even with an intact ID. Unselected rows are not inspected. Run `blood test -k 'packed instance raster'` in the repository for malformed rows and valid boundary cases.

The [scene view contract](../engine/scene_passes.blood) supplies the three lenses. Visibility conservatively tests the axis-aligned cube of each instance against the [chunk frustum](visibility.md#resident-chunks). Normals are quantized to 1,024 steps and the plane offset expands outwards by a bound on the rounding error. The fixed-point representation makes CPU and compute decisions reproducible. The eye after any reflection must fit the local ±512 m range. A clipping plane may originate outside the cell. The packed 32-bit offset saturates at ±536,870,912 after outward rounding. The largest possible box contribution is 3 × 1,024 × (512 + 64) × 256 = 452,984,832, so saturation preserves the sign even at the corners. Projected diameter uses rounded focal pixels over axial depth. Near crossings use the finest tier. Grove sets thresholds of 4 and 20 pixels. Each view starts independently, without hysteresis.

## Execute on Metal

[Open the renderer](../platform/instances.blood) with the [instance shader](../platform/instances.metal), three meshes, capacity, target extent and the host's indirect capability preference. The renderer combines the three meshes into one [resident chunk](../engine/chunks.blood), shifts the indices for each tier and binds the shared vertex and index buffers once per view. Edit the returned renderer's `items` pool in place. Keep that pool attached and let `render_instances` handle acknowledgments. Use `has_indirect` after initialization to choose the route. `close_instances` releases the compute pipeline, rows, membership buffer, targets, queue and geometry.

[Render one view](../platform/instance_submission.blood) with `render_instances`. Direct mode performs CPU selection and one indexed instanced draw per nonempty tier. A missing compute pipeline or indirect buffer leaves the direct route available. An explicit indirect call on such a renderer returns `indirect_unavailable`. When combining this with the render graph, expose `has_indirect` as the target's indirect feature bit. A preferred request can use the direct fallback. Grove requires both routes for its device comparison.

Indirect mode copies three 32-byte draw records from a persistent reset buffer and dispatches one compute thread per live row. Active lanes in each SIMD group count members of each tier and reserve one contiguous range per occupied tier. Each member uses its exclusive prefix to find a unique slot within that range. The [Metal argument layout](https://developer.apple.com/documentation/metal/mtldrawindexedprimitivesindirectarguments) occupies the first five words of each record. The sixth is an overflow counter. The renderer issues three indexed indirect commands, including empty tiers. Each tier has space for every slot, so the GPU member buffer reserves `96 + 48 × capacity` bytes rounded up to 4,096. Rows separately reserve `48 × capacity` bytes. These limits exclude staging, mesh buffers, render targets, driver overhead and diagnostic readback.

Audit mode blits the actual GPU arguments and members into a readback texture. It checks every stable ID, slot and assigned tier against the CPU reference, allowing arbitrary atomic append order. Duplicate, stale, missing and overflowing results fail. Six audited views per size cover all lenses before and after edits. At 100,000 instances one more pair checks all IDs and tiers from the ridge. Each also requires byte-identical direct and indirect PNGs. Grove rejects an unchanged camera image after the edits. Equal-depth overlapping surfaces can be order-sensitive, so the fixture uses separated trees.

## Reproduce

Use Blood 0.0.19 and run `blood run rakt.bench` from the committed checkout. The **Instance sweep** row includes the three CPU reports. To reproduce the separate game export run the following commands.

```sh
set -e
stage=$(mktemp -d)
git archive HEAD examples/instances examples/consumer/kit | tar -xf - -C "$stage"
game="$stage/examples/instances"
cp -R "$stage/examples/consumer/kit" "$game/kit"
git archive HEAD LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal platform/instances.blood platform/instance_submission.blood platform/instances.metal | tar -xf - -C "$game/kit"
cd "$game"
blood check
blood test
blood build grove.route -o grove-cpu
for n in 1 1000 100000; do ./grove-cpu "$n"; done
```

Each run uses a fresh process and 36 frames. The game checks every selected stable ID and tier against independent floating-point box intersections for all three views before and after edits. Frame 18 changes slots 0, 1 and the last slot where present. It compares the patched buffer against a full rebuild. A camera move alone must leave every row clean. CPU p95 uses nearest rank and includes view preparation, visibility, membership packing, rasterization and the edit frame. The verification walk, rebuild and PNG writes are outside that timer. The draw counts describe direct and unbatched submission lists. CPU upload sizes are the actual packed payload lengths.

## View across a streamed cell

The 100,000-instance CPU run also looks down from (0, 410, −500) m
with an 8 km far distance. That distance describes the camera. All trees
still occupy a single local cell. The former plane-origin check rejected
the entire view. The new check keeps all 100,000 IDs, slots and detail
tiers. Grove compares the list with independent floating-point boxes and
the same camera with no far limit. Changing only the limit to 100 m
must leave zero IDs. A separate oblique-plane regression keeps one of
three boxes, even though the plane starts outside the cell.

The command above writes `grove-ridge.png` and reports
`ridge_visible`. This extra check runs outside the 36 timed frames.
Selection means a box passed the view tests. Trees can overlap or cover
less than a pixel. GPU submission below 1 ms on the target Mac remains
unmeasured for this view.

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

## Apple silicon trial

Run `blood run rakt.bench -- --metal` on an Apple silicon desktop. To run just Grove, continue from the exported game directory.

```sh
app=Grove.app/Contents
mkdir -p "$app/MacOS" "$app/Resources"
cp grove/Info.plist "$app"
cp kit/platform/instances.metal "$app/Resources"
blood build grove.main -o "$app/MacOS/grove"
codesign --force --sign - Grove.app
codesign --verify --strict Grove.app
open -n -W Grove.app
cat grove-results/instances.json
```

The device trial times 36 frames per mode per size in alternating order, then 36 indirect frames on the ridge for 252 timed frames altogether. It records command-buffer GPU durations in microseconds, blocking frame times in nanoseconds, draw counts and uploaded bytes, including per-view constants. The audit frames and initial geometry and row uploads are reported separately.

The [benchmark](../bench/instances.blood) requires all 100,000 IDs after edits in the ridge view and an exact direct/indirect image pair. Each timed ridge view uploads 256 control bytes and copies 96 resident bytes to reset the arguments. It issues three indirect draws and uploads no instance rows. The benchmark sorts the 36 raw samples and requires the 35th host time through command-buffer commit to be under 1 ms. It checks the blocking and GPU times separately. A Linux run skips this device comparison. See [device draw commands](device-draw.md) for an independent test that also checks complete pixel coverage on Vulkan.

### Earlier Apple M5 sweep

Blood 0.0.19 on Darwin arm64 ran the [combined desktop export](https://github.com/notakshayp/rakt/commit/f440e952a0d5e65a1ec993c77e005bb6d465d23e) before the combined geometry, SIMD reservation and timed ridge changes. These results are a baseline only. The 18 reference views agreed in both image bytes and selected membership. [Raw frame times and GPU samples](evidence/grove-metal/instances.json) cover 216 blocking frames. The table shows totals per 36 frames followed by p95. GPU time covers the command. Frame time includes the wait for completion.

| Instances | Path | Draw calls | Uploaded B | GPU ms | Frame ms |
| ---: | --- | ---: | ---: | ---: | ---: |
| 1 | Direct | 24 | 3,840 | 0.974 | 1.476 |
| 1 | Indirect | 108 | 12,672 | 1.583 | 2.705 |
| 1,000 | Direct | 108 | 144,000 | 0.863 | 1.499 |
| 1,000 | Indirect | 108 | 12,672 | 2.009 | 2.587 |
| 100,000 | Direct | 108 | 14,060,352 | 4.763 | 6.675 |
| 100,000 | Indirect | 108 | 12,672 | 21.386 | 22.239 |

| 100,000 direct | 100,000 indirect |
| --- | --- |
| ![Direct](evidence/grove-metal/direct-100000.png) | ![Indirect](evidence/grove-metal/indirect-100000.png) |

The largest population took a 4,800,000 B initial row upload and a 144 B edit. Indirect selection cut per-frame transfer traffic substantially at this size, but p95 frame time grew by 15.564 ms. Even for one instance this path issues the three possible draws each frame. Use direct submission by default for this fixture and profile the tradeoff on each target.
