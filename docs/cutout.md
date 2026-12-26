# Opacity masks for cutouts

A leaf card can have holes through which a second leaf or a rock is visible. Those holes must leave depth and surface IDs untouched. The [Prism reference](../examples/consumer/prism/cutout.blood) compares the CPU rasterizer's color, object ID and reciprocal depth to a per-pixel rule. It repeats the check in reverse draw order.

## Reproduce

Run `blood run rakt.bench` with Blood 0.0.19 from a clean checkout. Find **Prism opacity** in the [portable report](benchmarks.md). To run only this fixture, use the [separate consumer workspace](metal-consumer.md) exported from the current commit and run `blood run prism.cutouts` there.

```json
{"ok":true,"bytes":85,"covered":[32,8,2,1],"checked":128}
```

The front plane has a checker mask. The rear plane has vertical stripes. Of the 64 pixel centers per order, 32 should see the front at 1 m, 16 the rear at 2 m and 16 the cube at 4 m. Each accepted cell is drawn as a small opaque quad. Discarded cells never enter the rasterizer.

## Blood API

Call [`rakt.spatial.cutout_mips(side, cutoff, source)`](../engine/cutout.blood) with a square power-of-two side from 1 through 4096, a threshold from 1 through 255 and exactly one row-major byte per texel. It returns `.None` for invalid sizes or thresholds. The returned mask owns its bytes. Each level stores its side and offset into the packed R8 chain. Source storage can be reused immediately. The temporary reduction uses one 32-bit sum per input texel.

`rakt.spatial.cutout_sample(mask, level, x, y)` tests a nearest texel against the cutoff. Invalid coordinates and levels return false. Treat a generated mask as immutable.

A plain box filter turns the 8 × 8 checker into uniform 128s. At cutoff 128 that would cover all 16 texels in the next mip. This implementation keeps the eight highest-ranked texels, distributing equal ranks across rows. Each mip uses sums of original pixels to avoid propagating adjusted values. The nearest representable coverage rounds half upward, so the single last texel is opaque. Packed bytes measure CPU storage only.

## Metal geometry pass

A transparent texel must leave the next object visible. In these direct Metal readbacks, orange is the front checker, dark blue is the striped card and bright blue is the cube. Black is empty space. The [fragment shader](../examples/consumer/prism/opacity.metal) discards holes before writing the surface. Red and blue identify the material. Green encodes the winning fragment's reverse depth multiplied by 128.

| Front | Behind both cards | Reflected view | Light view | Transparent replacement |
| --- | --- | --- | --- | --- |
| ![Front](evidence/opacity-0.png) | ![Rear](evidence/opacity-1.png) | ![Inverted vertical basis](evidence/opacity-2.png) | ![Offset light](evidence/opacity-3.png) | ![Cube alone](evidence/opacity-cube.png) |

The [standalone consumer](../examples/consumer/prism/opacity.blood) builds a 16 × 16 atlas and compares every pixel to a Blood reference computed from the projected texel and distance to each surface. The rear camera sits between the two cards and the cube, facing back toward the cards. Four orthographic views × five explicit mip levels × two submission orders × two target sizes (64² and 128²) gave **80 matches across 819,200 pixels**. The reflected and light views exercise geometry from those projections. Full shadow and reflection compositing and direct depth texture readback remain outside this test.

### Bind the mask

1. Open the indexed renderer and call `rakt.mac.upload_opacity(mut g, mask)` before drawing a shader that samples `[[texture(0)]]`. Check for an empty error string. The slot starts unbound. Shaders without masks can omit the texture entirely.
2. The renderer copies a complete packed R8Unorm chain. You can release the CPU bytes after upload. The geometry pass binds one shared atlas across draws. The game assigns UVs, a sampler and a threshold. Prism uses four bytes of the vertex surface word in descending order of significance for material ID, cutoff, U and V. Material selects a tile. A normalized nearest sampler reads opacity. The cutoff and material stay constant across a triangle.
3. `no_metal_device`, `invalid_opacity_mask` or `opacity_texture` leaves the previous binding intact. Resizing the target preserves the texture. A successful replacement releases the old texture. `rakt.mac.shutdown(mut g)` releases the last one. Prism tests both an invalid replacement and a transparent 1 × 1 mask.
4. The single R8 mask preserves coverage across its whole extent. Very small mips can merge tiles. Use the [scene binding](#per-material-scene-masks) for independently filtered materials.

### Camera motion

[Near](evidence/opacity-move-0.png) · [Receding](evidence/opacity-move-16.png) · [Far](evidence/opacity-move-119.png) · [Raw GPU timestamps in microseconds](evidence/opacity.json)

The perspective camera backs away 160 m at 320 × 180 with automatic mip selection. After 12 warmup captures, all 120 measured draws reused the same texture, vertex and index buffers. **341 bytes** of packed mask data were uploaded once and **zero** mask or mesh bytes were uploaded during motion. This excludes driver alignment, the camera update and offscreen targets. Each capture allocates a color target and reads it back for inspection.

| GPU p50 | p95 | p99 | Maximum |
| --- | --- | --- | --- |
| 0.924 ms | 12.433 ms | 22.770 ms | 46.277 ms |

Nearest-rank percentiles from one Apple Silicon run of `dolly_gpu_us`. The spread is large. The GPU timestamps exclude CPU work to encode the PNG and do not establish a live frame rate. The separate `gpu_us` array covers the 80 fixed comparisons.

### Reproduce on Apple Silicon

Run `blood run rakt.bench -- --metal` from a clean checkout and look for **Prism opacity on Metal**. To isolate the check and retain the images, start at the repository root with Blood 0.0.19 and the macOS command line tools.

```sh
set -e
stage=$(mktemp -d)
git archive HEAD examples/consumer | tar -xf - -C "$stage"
root="$stage/examples/consumer"
git archive HEAD LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal | tar -xf - -C "$root/kit"
cd "$root"
mkdir -p Prism.app/Contents/MacOS Prism.app/Contents/Resources
cp prism/Info.plist Prism.app/Contents/
cp prism/prism.metal prism/opacity.metal Prism.app/Contents/Resources/
echo yes > Prism.app/Contents/Resources/opacity-check.txt
blood build prism.main -o Prism.app/Contents/MacOS/prism
codesign --force --sign - Prism.app
codesign --verify --strict Prism.app
open -n -W "$root/Prism.app"
cat "$root/prism-results/opacity.json"
```

Expect `ok`, `reused` and `replaced` to be true. If a comparison fails, inspect `actual.png` and `expected.png` beside the report.

## Per-material scene masks

Each card can have a separate RGBA source image, cutoff, address mode and UVs. The engine cooks the images into a shared texture and stores one record per addressable material. A rejected fragment leaves the previous depth and surface intact in the camera, mirror and light passes.

1. Use [`atlas_mips`](mips.md) with a square, power-of-two `AtlasIsland` for each card. Set `cutoff` to 1–255 for opacity. A zero cutoff reserves alpha for ordinary material data. The cooker preserves coverage independently for each card and rebuilds its border at every level.
2. Open the [scene renderer](metal-consumer.md#render-a-scene-with-shadows-and-a-reflection). Bind the atlas with `upload_atlas(mut g,sheet,first)` before uploading cards. The first resident level can be a coarser mip. Keep the legacy `upload_opacity` texture bound, even if it is a single white texel. Island materials ignore it.
3. For each corner pass the result of `rakt.spatial.cutout_word(island,tiles,u,v)` to `append_world`. Indices 0–63 select a texture by input order. Choose 1–4 tiles along each axis. U and V are bytes from 0 to 255, normalized inside the material. Out-of-range selectors return `.None`. Keep the same selector and tile count at all three corners. The scene shader uses nearest texels and nearest mips with `.Clamp`, `.Repeat` or `.Mirror` addressing. It takes gradients before wrapping.
4. Replace the whole atlas to change the images. The renderer owns copies of the pixels and table until a successful replacement or `shutdown`. Resize preserves both. A malformed chain returns `invalid_atlas`. Removing a material referenced by a resident chunk, or changing its cutoff to zero, returns `cutout_in_use`. Replace or retire the chunk first. An unknown or disabled material returns `unbound_cutout` on chunk upload. Conflicting selectors within a triangle return `mixed_cutout`. Each failure preserves the earlier binding.

The surface word is `0xd0` in the high byte, a six-bit island index, two bits for the repeat count minus one and the two UV bytes. The [Metal vertex shader](../platform/scene.metal) reads a resident `uint4` table at vertex buffer 2. Each record stores the origin and side in resident texels, then the address mode in the second byte and cutoff in the low byte. The engine uses the existing `setVertexBuffer:offset:atIndex:` binding. Only the new material tag uses this table.

### Compare against actual gaps

From the [standalone consumer export](metal-consumer.md#render-a-scene-with-shadows-and-a-reflection), run `blood run prism.islands`. For the four levels, the expected checker counts are 32, 8, 2 and 1. The striped card retains 16, 4, 1 and 0. The [fixture](../examples/consumer/prism/islands.blood) uses alpha 200/201 at cutoff 201 on the first card and 63/64 at cutoff 64 on the second. The stripe texture repeats twice.

For the Apple Silicon run, follow the scene example with `islands` in `scene-check.txt` before signing, or run `blood run rakt.bench -- --metal` from a clean checkout. [Prism](../examples/consumer/prism/islands_gpu.blood) compares the resolved PNG to an opaque mesh made only of the passing cells. Both draw orders, two sizes (200² and 400²), four resident mip choices and four views give 64 comparisons. Removing the cards or filling all holes must change each full-resolution view at level zero. In the mirror test only the reflected view includes the cards. In the shadow test only the light does. Inspect `prism-results/islands.json` and the `holes-*.png` and `filled-*.png` pairs from an individual run.

### Mixed address modes

The `islands` device check also compares a card that mirrors U and clamps V with 90 opaque quads placed at the expected cells. A mirror-on-both-axes control must differ. The shared Metal run checks all 160,000 pixels and writes `prism-results/mixed-wrap.png`, `mixed-wrap-expected.png`, and `mixed-wrap-control.png` in the SDK workspace. The portable test samples the same 256 cell centers and checks 30 differences against the control. These are regression fixtures.

### Apple Silicon verification

The [Metal result](evidence/islands.json) matched all 64 physical references, **6,400,000 pixels** in total. The orange checker exposes the cyan stripes and blue cube. The controls in the second row close both cards.

| Front | Rear | Mirror only | Shadow only |
| --- | --- | --- | --- |
| ![A checkerboard with a second card and cube visible](evidence/holes-0.png) | ![Two overlapping patterns viewed from behind](evidence/holes-1.png) | ![Gaps in the reflected cards reveal a blue cube](evidence/holes-2.png) | ![Both card patterns cast shadows on the wall](evidence/holes-3.png) |
| ![Orange panel obscures the cube](evidence/filled-0.png) | ![An unbroken rear card](evidence/filled-1.png) | ![Solid cards reflected in the lake](evidence/filled-2.png) | ![Continuous shadow from both solid cards](evidence/filled-3.png) |

After switching back to the full atlas, the 200 × 200 camera moved 240 m away from the cards. Twelve warmups preceded 120 captures. The renderer retained 21,760 bytes of RGBA texels, 32 bytes of island records, one byte for the legacy mask and 1,320 bytes of geometry. No new mesh or material bytes were uploaded during the move. These are logical payload sizes, excluding alignment, camera constants and render targets.

| Offscreen GPU duration | p50 | p95 | p99 | Maximum |
| --- | ---: | ---: | ---: | ---: |
| Camera, 500² light, mirror and resolve | 0.318 ms | 1.931 ms | 2.303 ms | 2.621 ms |

Nearest-rank percentiles use the unrounded microsecond samples in `dolly_gpu_us`. The GPU duration excludes readback and PNG encoding. No drawable was presented.

The [shared portable run](benchmarks.md) on [75b2c75](https://github.com/notakshayp/rakt/commit/75b2c75ed9dcc445760c1d82c5502fe79ad0fe68) passed 42 checks, including the original 128 ID, depth and color checks, with 11 hardware skips. Three signed apps exercised the relevant Metal paths separately. The [original R8 test](evidence/islands-legacy.json) matched all 819,200 pixels in 80 comparisons. Its 341-byte texture survived 120 camera moves and rejected an invalid replacement. GPU p50 was 0.368 ms and p95 was 2.079 ms. The [lake regression](evidence/islands-lake.json) matched nine offscreen pairs and restored its original view after resizing. All eight saved R8 images and both lake images matched their earlier PNGs byte for byte.
