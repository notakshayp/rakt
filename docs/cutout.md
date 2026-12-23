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

This is a portable reference for [#13](https://github.com/notakshayp/rakt/issues/13). Hardware interpolation, per-material texture bindings, back faces, shadow and reflection targets, resize, resource replacement and moving-camera timings remain unverified.
