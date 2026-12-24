# Kiln transparent layers

[Cards and coverage](../engine/transparency.blood) · [Compositor](../engine/transparency_composite.blood) · [Metal shader](../engine/transparency.metal) · [Game](../examples/consumer/prism/kiln.blood) · [Shared checks](../bench/transparency.blood)

A steel shield moves in front of ten dark smoke cards, two intersecting stained panes, a deliberately ordered glint, eight strands of hair and eleven bright sparks. The game owns the artwork, scene depths, material choices, animation and budget. The engine evaluates visibility, ordering, soft intersections and compositing.

![Kiln at frame 11, sorted and weighted above, unguarded and depth-aware smoke below](evidence/kiln.png)

Read the top row from sorted to weighted. The bottom row shows unguarded bilinear and depth-aware upsampling. Pink marks smoke leaking onto the opaque shield. The same mask is applied to both lower images.

## Reproduce

Run `blood run rakt.bench` with Blood 0.0.19 in a committed checkout. The **Transparent layers** result includes the raw timings. To run only the independent game, export the SDK into a fresh directory.

```sh
stage=$(mktemp -d)
git archive HEAD examples/consumer | tar -xf - -C "$stage"
root="$stage/examples/consumer"
git archive HEAD LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal | tar -xf - -C "$root/kit"
cd "$root"
blood check
blood test
blood run prism.kiln
```

Open `prism-results/kiln/replay.json` and the matched PNGs `kiln-0.png`, `kiln-11.png` and `kiln-23.png`.

## Choose a method

```blood
let load = rakt.transparency.survey(scene) ?? return .None
let method = rakt.transparency.choose(load,.{smoke_fragments:14000,weighted_after:8})
let image = rakt.transparency.compose(scene,method) ?? return .None
```

Use the previous full-resolution survey for a one-frame delayed decision or survey immediately when content changes. The survey counts unique touched pixels, all visible fragments, peak overlap, hidden fragments, softened intersections and survivors by material. The fragment cap selects half-size smoke first. If the scene is below the cap and overlap exceeds the threshold, eligible smoke gets weighted blending. Otherwise sort all layers.

Provide a top-left, row-major opaque RGB and depth image with positive camera-axis depth in metres. The reference contract accepts up to 32 analytic cards over a 1 to 4096 pixel extent per axis. Coordinates and radii are pixels, RGB and opacity are linear fractions, shear is horizontal displacement per vertical pixel and slope is depth change per horizontal pixel in local coordinates. Only smoke may use band zero.

1. A fragment behind or at opaque depth is hidden. Fade the opacity of a surviving fragment over its last `soft_m` before intersection. Zero disables the fade.
2. Sort visible cards per pixel by band, then far to near, then stable ID. Intersecting panes may swap order across a scanline. Alpha uses source-over, while additive fragments contribute light and leave transmittance intact.
3. Only the background smoke band can use the two approximate methods. All higher bands, including the thin glint, hair and sparks, always use full resolution and exact authored order.
4. Weighted smoke accumulates RGB with weight `alpha / (1 + 0.03 × depth²)` and combines the normalized colour with alpha from the product of transmittances. Use the measured layer and composite differences to assess suitability.
5. Half-size smoke uses a premultiplied RGBA8 target rounded up on odd dimensions. Sample density at the centre of each 2 × 2 cell and take opaque depth from its lower-right pixel. The full-size pass fetches the four bilinear taps. Any mismatch between an anchor depth and the current pixel runs exact smoke there. This conservative rule can cost more on continuously sloped surfaces. `BilinearControl` bypasses the check for diagnostics.

## Interpret the measurements

The trial runs 24 frames at 192 × 108. `emit_ns` covers background, moving shield and card generation. `survey_ns` measures coverage and overdraw counting. Timed compositor calls include validation, scratch storage and output buffers. Sorting, weighted accumulation and half-size smoke use the identical emitted frame. The additional bilinear control is outside those timing samples.

- Colour error is mean absolute RGB difference in eight-bit display codes. Layer error compares all four premultiplied RGBA smoke channels. Both use the full-resolution sorted compositor as the reference.
- Edge leakage counts foreground-mask pixels where sorted smoke alpha is zero but a candidate has nonzero smoke. Thin errors compare full-resolution layer codes independently of smoke.
- The traffic model counts a 64-byte card per candidate, a 16-byte opaque texel per evaluation grid position, the depth and colour attachments, four bytes per sampled low texel and four per depth tap. It omits caches, compression, compiler spills and driver overhead.
- The weighted sum uses five float scalars per fragment. It needs no extra colour attachment in this single-fragment implementation. The frame buffer accounting includes BGRA8 and Depth32Float, with a four-byte placeholder texture. It excludes CPU oracle images and driver allocations.

## Measured replay

The [Linux x86-64 run at 0d5368b](https://github.com/notakshayp/rakt/actions/runs/51540472910/job/159287904596) produced the capture above. Shrinking only the smoke radii changed the first frame from 44,543 smoke fragments to 2,999 with all 32 cards still present. The broad sequence covered 278,098 of 497,664 pixel positions. It averaged 4.30 visible layers where touched and peaked at 13.

| 24 frames | Sorted | Weighted | Depth-aware half |
| --- | ---: | ---: | ---: |
| Smoke fragments | 978,253 | 978,253 | 431,379 |
| Full-resolution thin fragments | 218,550 | 218,550 | 218,550 |
| Mean smoke RGBA error | 0 | 0.1574 | 0.0682 |
| Mean final RGB error | 0 | 0.1232 | 0.0520 |
| Shield leaks | 0 | 0 | 0 |
| Logical target bytes | 165,892 | 165,892 | 207,364 |
| Modeled traffic, MB | 1,031.16 | 1,031.16 | 867.47 |
| Equivalent bandwidth at 60 fps, MB/s | 2,577.90 | 2,577.90 | 2,168.68 |
| Software composition p95, ms | 29.03 | 25.29 | 25.50 |

Unguarded bilinear leaked into 5,002 shield pixels. The guarded method recomputed 90,512 pixels on mixed depth footprints across the whole image. It shaded 55.9% fewer smoke fragments and reduced modeled traffic by 15.9%. The thin layer matched the reference throughout. These CPU timings come from a shared runner. The 60 fps row is a projection of logical bytes, independent of achieved frame rate.

## Run on Apple silicon

Coordinate one graphical `blood run rakt.bench -- --metal` run. **Transparency on Metal** creates an isolated KilnCheck app and uploads the same opaque image and cards. The sorted and weighted methods each use a fullscreen pass. The half-size method first draws smoke to a separate texture and then performs the guarded resolve and full-resolution thin layer draw in the same command buffer.

Read `prism-results/kiln-gpu.json` in sorted, weighted, half order. Each method warms once then records 24 GPU timestamps. The nearest-rank p95 is the 23rd sorted duration. The interval excludes CPU simulation, upload and readback. The check compares 1,492,992 pixels to the corresponding CPU solutions with a tolerance of two codes per channel. `peak_allocated` sums Metal resource allocation sizes for the live inputs and targets. `logical_mb_s` divides the modeled traffic by elapsed GPU time, in decimal MB/s. Hardware counters would be required for physical memory bandwidth. The portable profile omits those GPU measurements.

### Apple M5 comparison

The [standalone desktop run](https://github.com/notakshayp/rakt/commit/f440e952a0d5e65a1ec993c77e005bb6d465d23e) on Darwin arm64 with Blood 0.0.19 used the same KilnCheck application, shader and transparency code. Across 1,492,992 pixels, all three methods stayed within one channel code of their own CPU reference. This comparison checks implementation agreement. See the moving edge controls above for differences between methods.

| Method | GPU p95 µs | Peak allocation B | Logical traffic B | Modeled MB/s |
| --- | ---: | ---: | ---: | ---: |
| Sorted | 1,203 | 573,568 | 1,031,159,808 | 116,912 |
| Weighted | 941 | 573,568 | 1,031,159,808 | 245,456 |
| Half smoke | 483 | 671,872 | 867,472,360 | 167,079 |

The [24 GPU times per method](evidence/kiln-m5.json) exclude upload and readback. Each method uploaded 8,012,544 B. Half-size smoke cut GPU p95 on this fixture at a cost of 98,304 B more peak allocation. Modeled traffic counts logical accesses including cache hits. Physical DRAM bandwidth was unavailable.
