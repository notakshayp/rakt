# One indexed scene on two rasterizers

[Render graph](render-graph.md) · [Shader languages](shared-shaders.md) · [Linux requirements](linux-vulkan.md)

![A flight over a sandstone valley at first light, captured on software Vulkan](evidence/aerostat-vulkan.png)

[12-second film](evidence/aerostat.mp4) · [CPU, split](evidence/aerostat-cpu.png) · [Vulkan, fused](evidence/aerostat-vulkan.png) · [Game](../examples/consumer/aerostat/main.blood) · [Host](../examples/consumer/graphcheck/main.blood)

Six seconds into the flight, the orange balloon crosses the left cliff. The near basket should stay in front when the last pass paints the cliff. The picture also keeps the cloud silhouettes, balloon stitches and reflections in the river. Both 1280 × 720 files show frame 144. Their bytes are identical.

## Acceptance and limits set before measuring

- Feed the CPU and a validated software Vulkan device the same camera, vertices, indices and pass dependencies. Run both split and fused. Read back every pixel at 320 × 180 and 1280 × 720. Require zero differing RGB codes for the reference scenes, including edges. A one-code change in one visible triangle must be detected.
- Clear once, retain depth between groups and discard depth only after the final pass. Require reversed declarations to execute in dependency order. Count every pass and attachment. Reject unsupported requests, bad IDs, short lists, indices outside the mesh and unrepresentable inputs before upload.
- Allow one geometry buffer up to 128 MiB, one BGRA8 and one Depth32 target, and one four-byte readback per pixel. The executable profile spans 320 × 180 through 1920 × 1080 in integer steps. The upper bound for target and readback payloads is 24,883,200 bytes. Keep the logical traffic estimate separate from elapsed time and driver allocations.
- Write each vertex and fragment calculation once. Compile both stages as GLSL and HLSL on Linux and Metal where its compiler is present. Collect diagnostics from both streams. A build or validation error fails the check.

## One list for the two renderers

[Aerostat](../examples/consumer/aerostat) supplies the graph, the camera and three indexed meshes. Its package depends only on the SDK. There are no external assets. The game builds [silk envelopes, suspension lines and baskets](../examples/consumer/aerostat/fleet.blood) in world space. The [river and stone terraces](../examples/consumer/aerostat/valley.blood) use a shared grid with a finer spacing near the viewer. Every grid cell gives its two triangles the same first vertex for flat color. The camera moves above the valley as the craft drift and their burners fire.

```blood
let scene = aerostat.morning(144,4) ?? return 2
let .Ok(frame) = rakt.graph.capture_cpu(scene.graph,scene.layers.view_of(),scene.eye,true)
    else { return 1 }
```

The [host](../examples/consumer/graphcheck/main.blood) can pass those same arguments to [`vulkan.capture_graph`](../examples/consumer/vulkan/graph.blood) after the open device, scratch space and pipeline. It opens the validation layer and reuses one pipeline at both sizes. Device choice stays in the host.

```blood
let .Ok(q) = vulkan.graph_pipeline(d,mut p,folder) else { return 1 }
defer vulkan.drop_graph(d,move q)
let .Ok(picture) = vulkan.capture_graph(mut d,mut p,q,scene.graph,
    scene.layers.view_of(),scene.eye,true) else { return 1 }
let .Ok(delta) = rakt.graph.compare(frame,picture.frame,0.0) else { return 1 }
if delta.outside != 0 { return 1 }
```

1. Submit layers in declaration order, 82, 47, 13. The [schedule](../engine/graph_schedule.blood) follows dependencies to draw the sky at 13, balloons at 47 and valley at 82. The first pass clears color and depth. Split groups load both attachments from the previous group. A fused group draws all three layers before the store. Both routes discard depth at the end.
2. [`raster_plan`](../engine/graph_raster.blood) validates the camera, resource formats, indices, positions, layer IDs and byte counts before any upload. A layer gets one 16-byte-aligned vertex span and a contiguous index span. Its vertex holds three float32 coordinates and one color word. The low 24 bits of the first corner give the triangle's RGB.
3. The shared [vertex and fragment source](../engine/graph_shaders.blood) projects the positions, emits reversed depth and decodes RGB. Metal indexes through its draw command. Vulkan and HLSL read the index in the vertex stage. Dusk's CPU route emits all five source files for the compiler check and the Metal bundle.
4. `graph_capabilities` reports fusion on an open Vulkan 1.3 device with dynamic rendering. The central graph compiler falls back to split passes when fusion is unavailable. The adapter leaves tile memory, HDR, multisampling, framebuffer fetch, indirect draws and arrays disabled. The executable subset refuses operations it cannot realize.

The CPU gives both sides of an edge a small tolerance. A graphics device can give a center on the edge to just one side. [The fixture](../examples/consumer/aerostat/canvas.blood) places panel corners on an eighth-pixel grid before reconstructing their world positions at the original depths. The horizontal positions are one eighth past a half-pixel multiple. Connected vertices occupy different eighths vertically modulo half a pixel. In eighths, the change in X is divisible by four, the change in Y is not, and the distance in X to a pixel center is odd. No panel edge can pass exactly through a center on that grid. Both renderers receive the resulting world vertices unchanged. The comparator includes every edge.

## Reproduce

Use Blood 0.0.19 and the [Linux Vulkan tools](linux-vulkan.md#what-you-need). The picture check is offscreen. A display server is unnecessary. The main [shared benchmarks](benchmarks.md) stage the SDK and run both language and device checks. To run the pictures separately from a committed checkout, use a fresh directory.

```sh
stage=$(mktemp -d)
git archive HEAD examples/consumer | tar -xf - -C "$stage"
game="$stage/examples/consumer"
git archive HEAD LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal | tar -xf - -C "$game/kit"
cd "$game"
blood run graphview.main --release
blood build graphcheck.main --release -o graph-check
VK_LAYER_VALIDATE_SYNC=1 ./graph-check
cmp prism-results/graph/cpu.png prism-results/graph/vulkan.png
```

The CPU-only entry writes `prism-results/graph/morning.png`. The standalone checker reports its device, feature flags, group and pass IDs, payloads, times and mismatches. It always requests the Khronos validation layer. The environment variable also requests checks for missing memory barriers. The suite sets it and scans both output streams for validation complaints. The [Dusk instructions](render-graph.md#reproduce) reproduce the separate source export.

The [native software Vulkan runs](https://github.com/notakshayp/rakt/actions/runs/52767029309) rendered ten frames and matched all 4,896,000 pixels per comparison with both settings on each tested layer. The diagnostic verdict changed on Khronos 1.4.341 because that layer warns about the old variable.

| Ubuntu and Khronos validation | Old setting | New setting |
| --- | --- | --- |
| 24.04 and 1.3.275 | Clean | Clean |
| 26.04 and 1.4.341 | Deprecation warning | Clean |

The layer's information receipt confirmed synchronization validation under the new setting on both versions. The benchmark continues to reject validation complaints. [Issue #209](https://github.com/notakshayp/rakt/issues/209)

### Record the flight

The longer command checks all four pictures at every 720p frame. It saves the fused Vulkan image only after all comparisons agree. For a short interval, supply a first index and an exclusive end, for example `./graph-check film 144 145`. The full route writes `prism-results/graph/film-0-288.json` with one record per frame. FFmpeg is only needed to encode the silent recording.

```sh
./graph-check film
ffmpeg -framerate 24 -start_number 0 -i prism-results/graph/frame-%d.png \
  -frames:v 288 -an -map_metadata -1 -c:v libx264 -threads 1 -preset slow -crf 24 \
  -pix_fmt yuv420p -movflags +faststart aerostat.mp4
```

The 12-second recording plays 288 distinct 1280 × 720 frames at 24 fps.
The checked flight drew 403,422,822 triangles per rendering path. Each of
four comparisons covered 265,420,800 pixels. All 1,061,683,200 comparisons
agreed before video compression. The five saved Vulkan checkpoints also match
their corresponding PNG frames byte for byte. The MP4 is a viewing copy.

```text
frame 287  checked 265420800 pixels per pair  wrong 0
```

## Measurements

Blood 0.0.19 on Linux x86-64, [528a465](https://github.com/notakshayp/rakt/commit/528a46596a41acfd353edfa8168d36632b05212e), llvmpipe with LLVM 19.1.7 and the Khronos validation layer. A fresh export after [separating the CPU launcher](https://github.com/notakshayp/rakt/commit/021946654a5fc31e02a95c0b82c025ab59cc1b6a) reproduced both files and every report field except timings. At each of frames 0, 72, 144, 216 and 287 the host examined 57,600 and 921,600 pixels. Each of the first four rows covers all ten pictures.

| Comparison | Pixels | Different RGB values |
| --- | ---: | ---: |
| CPU split against CPU fused | 4,896,000 | 0 |
| CPU split against Vulkan split | 4,896,000 | 0 |
| CPU fused against Vulkan fused | 4,896,000 | 0 |
| Vulkan split against Vulkan fused | 4,896,000 | 0 |
| Separate control with one changed byte | 57,600 | 1,296 |

The [control](../examples/consumer/graphcheck/control.blood) draws a triangle with a 72-pixel base and a 36-pixel height over an overlapping rear triangle. Its sloping edge avoids pixel centers. Changing blue on its first vertex from 220 to 221 affected all 1,296 expected pixels by exactly 1/255. Adding 4,294,967,296 to one pass ID was rejected before allocation. The initial regression test also caught a near plane of 10⁴⁸ passing the CPU's checks even though the shader camera cannot hold it.

The [benchmark](../bench/graph_capture.blood) checks the two PNG files for
byte equality, decodes the image, and verifies its size and opaque pixels.
It reads from the bottom row upwards to recover the frame's pixel order.
For a zero-based index `i`, each packed RGB value contributes
`(1 + i % 257) * rgb` to the recorded sum. At frame 144 the 1280 × 720
sum was 1,203,235,756,475,280. Substituting the frame 216 record failed.
This sum associates the saved picture with the report. The four comparisons
in the table read corresponding RGB values directly.

The benchmark also checks whether the upload can hold all reported indices
and at least one vertex per draw. The [preflight tests](../engine/graph_raster_tests.blood)
try NaN and both infinities in each of the seven camera fields and check
that a pass ID of `u64.MAX` survives scheduling and comparison.

| Frame 144 | 320 × 180 | 1280 × 720 |
| --- | ---: | ---: |
| Indexed triangles | 182,978 | 1,396,526 |
| Upload bytes including alignment | 5,326,704 | 36,080,576 |
| Two targets plus readback bytes | 691,200 | 11,059,200 |
| Total device payload bytes | 6,017,904 | 47,139,776 |
| Reported buffer and image allocation bytes | 6,017,904 | 47,139,776 |
| Logical split attachment bytes | 2,073,600 | 33,177,600 |
| Logical fused attachment bytes | 230,400 | 3,686,400 |

The largest upload over the ten pictures was 37,196,848 bytes at frame 0. Both targets and readback together brought that capture to 48,256,048 bytes. The device releases each capture before the next. The control uses the same pipeline and its own shorter-lived buffers. These figures exclude host meshes, the CPU reference pictures, compiler data and driver overhead. Logical load and store counts describe the schedule only.

The separate three-triangle control uses 188 geometry bytes and the same 691,200 bytes for the two small targets and readback. Each of its three captures is released in turn.

The isolated release run used Blood 0.0.19 on an AMD EPYC 9V45 Linux x86-64 virtual machine with 16 GiB RAM and a four-core quota. It used the checker from [0219466](https://github.com/notakshayp/rakt/commit/021946654a5fc31e02a95c0b82c025ab59cc1b6a) on llvmpipe with validation enabled. Its ten views reproduced every field of the original report except elapsed times.

| Five captures per size, median and range | Split, ms | Fused, ms |
| --- | ---: | ---: |
| CPU 320 × 180 | 12.736 (12.716–16.091) | 14.025 (12.286–15.853) |
| Software Vulkan 320 × 180 | 27.296 (23.956–37.197) | 26.402 (23.698–35.509) |
| CPU 1280 × 720 | 139.026 (115.222–332.586) | 114.463 (102.773–169.716) |
| Software Vulkan 1280 × 720 | 186.099 (169.704–468.032) | 168.436 (155.093–198.328) |

The first 720p split capture accounts for both high values in that column. It stays in the sample. The checker always draws split before fused. Each frame has different geometry, so these five pairs cannot isolate a general speedup.

| Frame 144 at 1280 × 720 | Split | Fused |
| --- | ---: | ---: |
| CPU, isolated | 161.233 ms | 114.463 ms |
| Software Vulkan, isolated | 178.152 ms | 168.436 ms |
| CPU, earlier loaded run | 185.350 ms | 165.919 ms |
| Software Vulkan, earlier loaded run | 612.339 ms | 734.312 ms |

The earlier correctness run shared one CPU at low priority with other jobs. CPU time includes preflight. Device time includes the queue and readback copy and excludes host preflight, upload and the CPU read of the mapped bytes. Both exclude game mesh construction and PNG writing. These are offline captures.

Selected fields from the standalone check follow.

```json
{
  "ok": true,
  "device": "llvmpipe (LLVM 19.1.7, 256 bits)",
  "software": true,
  "validation": true,
  "control_pixels": 1296,
  "frames": 10,
  "pixels": 4896000,
  "wrong": 0
}
```

Repeating all ten views with synchronization validation enabled produced the same counts, signatures and PNGs. Both diagnostic streams remained clean.

Both GLSL stages and both HLSL stages compiled with `glslangValidator`. All four outputs passed `spirv-val` under Vulkan 1.3. The Linux run generated the Metal library. The Mac compiler check and execution on Metal and Direct3D 12 remain unverified here.

## Limits

This slice draws opaque, flat-colored indexed triangles. The game approximates light, haze, water and fabric on the CPU. It chooses a mesh for the view. Exact equality on these fixtures does not imply that arbitrary meshes and camera positions agree at every edge. The device waits for each readback and allocates new targets and geometry for each capture. Measuring a physical GPU, running Direct3D 12, sampled materials and a live cross-platform scene remain separate work.
