# Run indexed draws and calculations together

[Game](../examples/consumer/aerostat/dusk.blood) · [Plan](../engine/render_list.blood) · [Playback](../engine/render_playback.blood) · [Checks](../bench/render_list.blood)

The game holds the balloon flight at tick 144 while the player adjusts a
sunset look. Full redraw and retained edits produce the same picture. The
renderer can keep the original image when only the effect strengths change.
Movement, a different mesh, a camera cut, a resize or new effects require
a fresh plan.

| Original | Curve, bloom and sharpening |
| --- | --- |
| ![Morning flight](evidence/aerostat-cpu.png) | ![The same geometry with a sunset grade](evidence/aerostat-evening.png) |

## Supply a scene

The game returns a `rakt.render.Scene`. It supplies the existing
[render graph](render-graph.md), declaration-order indexed layers, a camera,
a curve of 256 RGB words and one to eight ordered adjustments. No graphics
API, shader names, descriptors, pointers or pipeline choices enter the game.
An engine host prepares the scene for the current device. Here is the
portable host, with one fresh draw and one edit.

```blood
let scene = aerostat.dusk(144,4) ?? return 1
let profile = rakt.render.Profile {raster:.{backend:.Cpu,fusion:true},retain:true}
let .Ok(plan) = rakt.render.prepare(move scene,profile,.{}) else { return 1 }
let seen = 0u64
let result = rakt.render.play_cpu(move plan,[.{mix:0},.{mix:256,reuse:true}],
    { list,rgb,time =>
        seen += 1
        rakt.render.layout(list).width==1280 && rgb.len()==921600 && time.counts.draws==3
    })
if result is .Err(_) || seen!=2 { return 1 }
```

The callback borrows bottom-first linear RGB codes until it returns. It
can stop the sequence by returning false. The host checks every edit before
upload. Mix and individual strengths range from 0 through 256 inclusive.
A missing or failed submission cannot seed a later edit. Even a new
allocation for the same plan starts with no retained image.

## What an adapter implements

`prepare` consumes the scene and validates resources, pass ordering, camera
and every index before scheduling any upload. Its [raster subset](graph-capture.md)
supports 1–256 ordered indexed layers, one 128 MiB maximum mesh upload,
one linear BGRA8 image and one reversed Depth32 image at integer multiples
of 320 × 180 through 1920 × 1080. `layout` describes all sizes, including
8-bit image rows aligned to 256 bytes. The device profile advertises the
features implemented by the adapter. `Require` rejects a missing feature.
With the default `Prefer`, the same decision in `prepare` applies to every
device.

| Feature | Available | Fallback |
| --- | --- | --- |
| Fusion | Consecutive compatible draws share attachments | End each group and load the prior color and depth |
| Tile depth | A single clear-to-discard group can use memoryless depth | Allocate an ordinary private depth image |
| Compute | Issue one 16 × 16 dispatch per effect | Apply the same integer filters after reading back the original |
| Retention | Reuse pixel list 0 for an edit | Draw again before applying the new settings |

When retention is enabled, the first edit has to draw. `setup` exposes the
immutable commands for one-time binding. `begin` selects the suffix to
execute for a given edit. The adapters call `start_frame` and `end_frame`
around this work, releasing all resources even when an observer refuses
an image. Each adapter compiles one graphics and one compute pipeline and
keeps them across scene sizes.

1. **Draw.** Bind the camera and the layer's aligned vertex and index spans.
   The draw carries group boundaries, load state and the final depth
   discard. The first group clears both attachments. Pass IDs 13, 47, 82
   must execute in that order even though the game declared them backwards.
2. **Copy.** Transfer BGRA8 to pixel list 0. This is the only unfiltered
   copy on the device. No host readback occurs between a draw and compute.
3. **Compute.** Read the previous list, a 1,024-byte table of RGB codes
   and 16 bytes of width, height, operation and strength. Alternate the
   output between lists 1 and 2. All lists contain a single little-endian
   word per pixel. Each kernel clips excess invocations at both edges.
   See the [integer shader and CPU equations](../engine/render_filter.blood).
4. **Read back.** Wait for the complete submission before reading. Check
   the exact active length and opaque output of each completed filter stack.
   The host takes care of row direction and any CPU fallback. At 1280 × 720
   the three pixel lists occupy 11,059,200 bytes in total. At 1920 × 1080
   they occupy 24,883,200 bytes. Attachments and host verification storage
   are additional.

The [Vulkan adapter](../examples/consumer/listvk/play.blood) uses dynamic
rendering, coherent buffers and transfer-to-compute and compute-to-compute
barriers. [Metal](../examples/consumer/listmetal/encode.blood) uses indexed
draws, a texture-to-buffer blit and tracked compute encoders. The
[D3D12 adapter](../examples/consumer/listdx/play.blood) binds structured
buffer spans and makes each split group a separate submission. Default
buffers return to `COMMON` between submissions. Each draw group requests
read access to the mesh. Each compute pass requests read access to the
curve, including retained edits that skip the draw. The transition
tracker skips a barrier if the binding already has read access. Each
adapter exposes `play` with its open native resources followed by the same
plan, edits and visitor as the portable host.

## Reproduce

Run these commands from the [exported consumer](graph-capture.md#reproduce).
Use Linux Vulkan 1.3 with the validation layers and glslang. On Apple
Silicon use `blood run listmetal.main --release`. On Windows run
`blood run listdx.main --release` with D3D12 and D3DCompiler.

```sh
blood run listcheck.main --release
VK_LAYER_VALIDATE_SYNC=1 blood run listvk.main --release
cd prism-results/render
cmp evening.png device-2.png
cmp evening.png device-3.png
```

The first command writes the two pictures and eight source files. The
[shared benchmarks](benchmarks.md) require byte-identical exports of the
[shared draw stages](../engine/graph_shaders.blood) and compute body.
Every language must be generated. A missing stage or failed compilation
fails its check. The suite builds six GLSL and HLSL stages on Linux and
both Metal libraries where Xcode's Metal compiler is available. Missing
compiler tools and devices have explicit skip rows. The Linux nightly
suite already installs the Vulkan tools and runs this group. Add
`-- --metal` or `-- --windows` to `blood run rakt.bench` for native runs.

Two checks cover the boundaries between submissions. Run both from the
exported game. The second needs the Linux Vulkan tools.

```sh
blood test --engine native --release -k listdx.
VK_LAYER_VALIDATE_SYNC=1 blood run listvk.main --release -- --pending
```

The first uses the simulated D3D12 device with the real adapter, pipeline
bindings and resource tracker. Two redraws and one retained edit take eight
submissions with split draws and four with fused draws, including upload.
Both issue six draws and nine dispatches. The simulator supplies opaque
black readback and checks that shutdown releases everything.

The Vulkan check submits real draw and compute commands and simulates
a fence timeout followed by a failed idle wait. The shared completion
path waits on the real fence before the adapter releases resources.
Expect code 2 and zero delivered frames from the first attempt. A retry on
the same device, command buffer, fence and pipelines must reproduce all
57,600 CPU pixels without a validation message.

Five cases compare every pixel. Each checks an initial submission and nine
pairs of full and retained edits, alternating the order within pairs.
The first four cases run split and fused at tick 0 at 320 × 180 and
tick 144 at 1280 × 720. The fifth disables fusion, retention and device
compute at tick 287. Both paths in that case must redraw and use CPU
filters. A deliberate one-code error must change exactly one comparison
in each case.

## Linux measurements

Blood 0.0.19 release, AMD EPYC 7763, four pinned logical CPUs, Mesa
llvmpipe LLVM 19.1.7, Khronos synchronization validation enabled. Three
runs each compared 38,304,000 pixels with zero differences and found all
five one-code controls. Each submitted 177 indexed draws, 59 image
copies and 228 dispatches. The five scene uploads totaled 88,281,488
bytes of aligned geometry. Edit preparation had zero heap calls.

Each cell below is the median of three run statistics, in milliseconds.
Within a run there were nine observations per path, so nearest-rank p95
is the slowest. The first command was timed separately. The wall interval
includes edit preparation, encoding, synchronization, readback and the
CPU fallback when selected. The independent CPU comparison, file output,
shader compilation and one-time uploads are outside that interval.

| Case | First | Redraw p50 / p95 | Retention requested p50 / p95 | Device p50, redraw → request |
| --- | ---: | ---: | ---: | ---: |
| 320 × 180 split | 83.574 | 67.791 / 244.826 | 1.876 / 6.172 | 65.884 → 1.243 |
| 320 × 180 fused | 67.872 | 64.727 / 74.633 | 2.064 / 3.297 | 63.107 → 1.434 |
| 1280 × 720 split | 380.620 | 368.393 / 492.497 | 16.152 / 18.660 | 364.837 → 14.028 |
| 1280 × 720 fused | 399.323 | 354.056 / 538.880 | 16.117 / 24.092 | 352.013 → 13.927 |
| 320 × 180 fallback | 59.828 | 45.819 / 53.680 | 47.007 / 54.512 | 41.939 → 44.362 |

Only edits with unchanged geometry, camera and coverage avoid the draw.
The 720p p95 values still exceed a 16.67 ms frame. Software Vulkan
validates the command stream. Physical Vulkan, Metal and D3D12 timings
and parity remain unmeasured. This path covers the shared indexed scene
and color calculations. The live water, shadow and sampled-material
bindings of the platform scene renderer remain separate.
