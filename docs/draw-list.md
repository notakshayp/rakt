# One draw list

[Code](../engine/drawlist.blood) · [Example](../examples/consumer/prism/borough.blood) · [Check](../bench/borough.blood)

`rakt.drawlist` decides what a view draws, and why. It joins savings that were separate before: it leaves out what is outside, hidden or facing away, takes simpler meshes far away, and draws equal things together. This is the CPU version. It also serves as the reference for the Metal renderer.

![A street and a hill in a town of 100,000 things, with plans of what was drawn](evidence/draw-list.png)

In the plans, green things were drawn, orange ones are hidden, and dark ones lie outside the view. The white dot is the eye.

## Use it

1. Turn each mesh into a `level`, from fine to coarse, and give the error of the coarse ones in metres. A `model` holds the levels.
2. Put all `Thing`s into a `world`.
3. Call `begin`. It returns what was visible a frame ago. Draw that.
4. Pass its depth to `finish`. It returns what came into view. Draw that too.
5. Call `remember` with the depth of the whole picture.

A thing is left out only when it is certain to be hidden, so nothing pops in late. After a camera cut, start with a new `past`.

A piece’s direction (`way`) and minimum cosine (`cut`) describe a cone around its triangle normals. When you build a `world`, it checks these hints against the vertices once. If the cone misses a normal or the hint is invalid, that piece skips the facing test. Other pieces can still be culled.

## Move things

`add`, `change` and `remove` alter single things. A thing keeps its number until you remove it. Writing to `things` directly alters nothing that is drawn. `stand_in` places a corner of a thing, and answers with `None` for a number that no thing has now. Call `refresh` once after the changes of a frame. Forgetting it costs time, never pixels.

- `turn` spins a thing around the vertical axis. `lean` first turns it in any direction.
- `blend` above 0 mixes two meshes while a thing passes from one to the other. Draw a pixel only when `shows` says so for the `show` of the item.
- `adapt` draws the first view without depth rejection and checks up to 512 boxes against the finished depth. A sample can only enable full tests on the next frame. It cannot hide a thing. If full tests cost more than they save for eight frames, they rest. While resting, the next survey runs every 12 frames. The sampled slot rotates within each interval.
- `testing(work)` and `surveying(work)` describe this frame. `idle(past)` describes the next decision. The cost model uses triangles saved per box tested, including the work of remembering drawn objects. It makes the same decision on every worker count without reading a clock.
- `refresh_shared` refits the dirty cells in parallel for dense edits. A moved or removed interior object does not require shrinking its old cell. An invalid scale, rotation or transformed box fails before the slot or cell changes.
- `begin_shared`, `finish_shared` and `remember_shared` produce the same ordered lists as their serial counterparts. To keep output and group capacity across frames, allocate one `scratch()` and one `empty()` list per view. Use `begin_into` in place of `begin_shared` as in [the example](../examples/consumer/prism/traffic.blood).

```blood
let work = rakt.drawlist.begin_into(w,lens,.{adapt:true,blend:0.25},past,mut buffers,mut first)
// Draw first and supply its current depth.
let extra = rakt.drawlist.finish_shared(w,mut work,depth.view_of())
// Draw extra and supply the complete depth.
rakt.drawlist.remember_shared(w,mut work,depth.view_of(),mut past)
```

When no full depth test is due, workers can select and group in a single walk through the cells. A wholly visible cell needs no individual plane tests. Only a conservative bound on projected error can select the coarsest mesh for an entire cell. A six-plane shortcut requires six verified, exactly aligned cones in model space. Other geometry keeps the general facing test. The grouping path needs at least 2,048 live things and 32 cells, at most 256 total pieces, and at most 64 pieces per level. A bin fixes the model, level and piece. Workers write only the 24-bit slot and 8-bit fade to its temporary storage. A world with more than 16,777,216 slots, including holes, takes the general path so no slot is truncated.

A short pass counts each bin in input order and assigns its output range. Workers expand disjoint blocks of 8,192 items in parallel, even when a block cuts through a bin. Small outputs need no second worker dispatch. Both paths return the same full `Item` and `Group` records in model, level, piece and input order. Only buffer capacity is reused. When no survey or hidden test is due, the next history comes directly from the per-slot decisions.

`reasons` holds one entry for each thing: `Outside`, `Hidden`, `Seen` or `New`. `Steps` turns each saving on or off.

## Check it

Run `blood test -k rakt.drawlist` in the repository. In an [exported SDK](motion.md#reproduce), `blood test -k 'a reversed facing hint'` compares the selected triangles with a draw that skips culling. Reversing one hint used to hide all 2,628 pixels of a front-facing triangle. The fixed image matches the reference in color, object ID and depth (within 1e-9) at all 320 × 180 pixels.

| Before | Fixed |
| --- | --- |
| ![Empty frame after a reversed hint hid the triangle](evidence/facing-before.png) | ![Triangle visible with the same reversed hint](evidence/facing-fixed.png) |

The **One draw list** row in the [shared suite](benchmarks.md) runs the example. In an exported SDK:

```sh
blood run boroughcheck.main --release
```

100,000 things in the street, at 320 × 180:

| Savings | Draws | Triangles | Choose | Draw |
| --- | ---: | ---: | ---: | ---: |
| All | 85 | 23,936 | 3.2 ms | 3.9 ms |
| Without leaving out what is outside | 113 | 1,152,056 | 7.7 ms | 81.7 ms |
| Without leaving out what is hidden | 72 | 660,151 | 9.1 ms | 75.9 ms |
| Without simpler meshes | 62 | 237,410 | 3.6 ms | 23.3 ms |
| Without leaving out what faces away | 114 | 39,068 | 3.0 ms | 6.3 ms |
| Without drawing equal things together | 6,252 | 23,936 | 3.7 ms | 4.0 ms |
| None | 660,000 | 14,448,920 | 33.6 ms | 1,339 ms |

| All savings against none | Things | Triangles | Choose and draw |
| --- | ---: | ---: | ---: |
| Street | 1,000 | 3,323 of 143,872 | 2.1 ms instead of 16.2 ms |
| Hill | 1,000 | 9,542 of 143,872 | 2.8 ms instead of 18.6 ms |
| Street | 100,000 | 23,936 of 14,448,920 | 7.1 ms instead of 1,373 ms |
| Hill | 100,000 | 711,556 of 14,448,920 | 97 ms instead of 1,408 ms |

| Measured | Result |
| --- | ---: |
| Pixels that differ from drawing every thing with the same meshes | 0 in 28 pictures |
| Things that show although their reason says outside or hidden, 60 frames | 0 |
| Pixels that show another thing because of simpler meshes, most | 4.8% |
| Memory for 1,000 and 100,000 things | 0.4 and 26.4 MB |

The tables above are historical single-core Linux measurements. The current moving route keeps a copy of the common upright transform in cell order. This trades about 6 MB per 100,000 slots for fewer scattered reads.

## Moving draw list

The [shared benchmark](benchmarks.md) runs the original street and hill replays on 1, 2, 4 and 8 requested workers, then a harder route on four. The original route requests 100 replacements but skips houses. It completes 3,607 replacements per view in 40 frames. The stress route moves 5,000 objects and replaces 5,000 **other** objects in every frame. It keeps 100,000 live slots throughout.

After [exporting the SDK](motion.md#reproduce), run in its root with Blood 0.0.19.

```sh
blood build trafficcheck.main --release -o traffic-check
BLOOD_THREADS=4 ./traffic-check
BLOOD_THREADS=4 ./traffic-check --stress
BLOOD_THREADS=4 ./traffic-check --stress --verify
```

`--stress` first checks the parallel lists against the serial code, including group ranges, masks, reasons and work counts. Both views start at tick 0. The street tests hidden objects after its first survey. The hill takes four surveys and omits the full test on all 40 ticks. Drawing everything at the same level of detail must give identical color and object ID and depth within 1e-9. The default comparison checks ticks 0, 13, 26 and 39 of each view. The stress run repeats both routes without the serial reference in the loop. Its decisions and sampled PNGs must give the same digest as the proof.

`--verify` compares all 80 frames and saves them under `prism-results/traffic`. This is a correctness check. For timing use the run without `--verify`. The `play_p95_ns` target is under 5,000,000 on four workers in **each** view. This includes the first selection, the second selection after the opaque draw, and the update of visibility history. It excludes drawing and editing. `change_p95_ns` measures edits and cell refits separately. The report sorts 40 samples and takes indices 20 and 38, as on the original route. It reports misses on shared hosts without changing game decisions or the correctness verdict.

On Linux x86-64 with Blood 0.0.19 in release mode, the stress route with four workers compared 4,608,000 pixels across both views in `--verify`. No pixel differed. The independent replay and the serial proof gave the same digest, `fd9eda61fa22016ba66101051cebc085cf9db237734b7e500869a669e73704be`. The largest change on approaching the tree fell from 56 pixels to 12 when mixing meshes. The stress world used an estimated 32,454,968 bytes.

[Watch the CPU reference replay](evidence/traffic-210.mp4) at 10 recorded frames per second. Street starts at 0 s and hill at 4 s. These are the two 320 × 180 cameras in the stress replay. Playback speed does not measure rendering speed.

## Device frustum candidates

Use `rakt.drawlist.frustum_rows` to pack the resident bounds and camera planes for the shared `draw_frustum` calculation. The mask uses stable world slots and clears removed entries. Near a plane, it can keep an extra candidate to protect visible geometry against single-precision rounding. A view or input outside the supported range can still use `begin` on the CPU.

After exporting the standalone SDK with Blood 0.0.19 and installing the [Vulkan dependencies](linux-vulkan.md#what-you-need), run from the export root.

```sh
blood run shadecheck.main --release -- frustum
```

The [shared suite](benchmarks.md) compares every returned slot against the original CPU draw-list decisions in the street and hill at tick 5, at 320 × 180. With the plane checks disabled, the same Vulkan sequence must retain every live slot. Measured on Linux x86-64 with llvmpipe (LLVM 19.1.7) and Vulkan validation enabled:

| Slots | View | Planes disabled | CPU candidates | Vulkan candidates | Device buffer bytes |
| ---: | --- | ---: | ---: | ---: | ---: |
| 1,000 | Street | 999 | 569 | 569 | 40,240 |
| 1,000 | Hill | 999 | 970 | 970 | 40,240 |
| 100,000 | Street | 99,999 | 68,133 | 68,133 | 4,006,432 |
| 100,000 | Hill | 99,999 | 70,757 | 70,757 | 4,006,432 |
| 5 | Near and far planes | 5 | 2 | 3 | 416 |

Each view uses four dispatches and one submission. After the mask, `count_kernel` counts candidates in runs of 128 slots. `offsets_kernel` scans the block totals. `scatter_kernel` then writes each run to a disjoint range in original slot order. Insert a compute barrier between passes. There is no intermediate CPU readback. Allocate `draw_blocks(slots)` totals, one more offset than totals and space for every input slot in the output. The final offset gives the length. Use the CPU for more than 1,048,576 slots.

The large case takes 1,590 groups including the scan. Device buffer costs cover inputs, scratch, output and parameters. The reported `device_ns` measures the four dispatches together and excludes packing, upload and readback. The no-plane and all-removed controls each reuse these buffers. The check compares every mask value, every block offset and each resulting slot. The unwritten suffix must retain its sentinel even when the list becomes empty. No CPU candidate was dropped. The extra candidate lies 0.001 m beyond the 32,768 m far plane, where float32 cannot reliably distinguish the two distances.

Occlusion, LOD, batching and indirect draws stay in the existing paths. The Metal compiler check covers generated shader source when available. Running it in the live Metal renderer and measuring it on Apple Silicon are open.

## Limits

- The Metal renderer does not use this yet. Selection on the GPU, indirect draws and GPU time are open.
- Mixed meshes cost the triangles of both.
- A thing may not bend. Characters need their own bounds.
- The world byte count estimates occupied records. It excludes spare vector capacity, the output list and temporary work. The caller can reuse group and item storage. Visibility history, transient lists and the depth hierarchy can still allocate.
