# One draw list

[Code](../engine/drawlist.blood) · [Example](../examples/consumer/prism/borough.blood) · [Check](../bench/borough.blood)

`rakt.drawlist` decides what a view draws, and why. It joins savings that were separate before: it leaves out what is outside, hidden or facing away, takes simpler meshes far away, and draws equal things together. This is the CPU version. It also serves as the reference for the Metal renderer.

![A street and a hill in a town of 100,000 things, with plans of what was drawn](evidence/draw-list.png)

In the plans, green things were drawn, orange ones are hidden, and dark ones lie outside the view. The white dot is the eye.

See [draw commands from the device](device-draw.md) for an alternative that writes indirect commands, uses a single resource table and checks the resulting pictures against this CPU list.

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
- `adapt` rests the test for hidden things when it saves less than it costs, and looks again after 60 frames. The picture is the same either way.
- `begin_shared`, `finish_shared` and `remember_shared` use every core and return exactly the same lists.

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

The **Moving draw list** row moves 5,000 of the 100,000 things in every frame. 100 more leave and arrive.

```sh
blood build trafficcheck.main --release -o traffic-check
BLOOD_THREADS=4 ./traffic-check
```

| Choosing while things move | 1 worker | 2 workers | 4 workers |
| --- | ---: | ---: | ---: |
| Street, p50 and p95 | 2.3 and 3.4 ms | 1.7 and 4.0 ms | 1.4 and 1.9 ms |
| Hill, p50 and p95 | 8.7 and 14.7 ms | 5.3 and 9.4 ms | 3.5 and 6.2 ms |

| Measured | Result |
| --- | ---: |
| Moving 5,000 things and swapping up to 100, p95 on one core | 3.7 ms |
| Wrong pixels in 8 pictures compared with drawing everything | 0 |
| Frames from the hill in which the hidden test rested | 33 of 40 |
| Most pixels that change in one small step towards a tree, switching at once | 56 |
| The same with mixed meshes | 12 |

The slow frames from the hill are those that run the test to see whether it pays.

Times in the first two tables are single measurements from one core of a shared Linux x86-64 virtual machine, with the CPU renderer. That renderer gains nothing from fewer draws, unlike graphics hardware.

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
- Lists are made anew in every frame, which takes new memory.
