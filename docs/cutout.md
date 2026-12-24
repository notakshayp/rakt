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
4. Coverage is preserved across the whole atlas. Very small mips can merge tiles. Separate coverage per tile and independent texture objects per material are still open in [#13](https://github.com/notakshayp/rakt/issues/13).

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
