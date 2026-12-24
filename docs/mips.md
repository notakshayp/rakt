# Texture atlas mips

Shrinking a finished atlas mixes neighboring images. A red tile beside a green one gets a green edge that grows with distance. [`rakt.spatial.atlas_mips`](../engine/texture_mips.blood) shrinks each island alone and rebuilds its gutter at every level. For [#69](https://github.com/notakshayp/rakt/issues/69).

## Reproduce

Export the [separate consumer workspace](metal-consumer.md#check-assets-before-opening-metal) from the current commit with Blood 0.0.19, then run `blood run prism.texture_mips` there. No GPU is needed. Expect exit 0 and this line.

```json
{"ok":true,"levels":4,"bytes":87040,"checked":48600,"mismatched":0,"neighbor_green":0,"unpadded_bleeds":144,"half_srgb_linear":[188,128]}
```

The [Prism check](../examples/consumer/prism/texture_mips.blood) puts a red and blue pattern of fully on or off texels beside pure green tiles. It samples UVs from -2.25 to 3.25 in clamp, repeat and mirror, at four levels, as color and as data.

| Field | Meaning |
| --- | --- |
| `mismatched` | Samples that differ by more than 0.005 from an endless wrapped plane computed without an atlas. Rounding to a byte can cost 0.0045. |
| `neighbor_green` | Samples with any green at all. |
| `unpadded_bleeds` | Samples, of 324, with green when the same tiles touch without gutters. It shows that the check can fail. |
| `half_srgb_linear` | The byte for half black and half white, first as sRGB color and then as linear data. |

## Blood API

```blood
let islands:Vec<rakt.spatial.AtlasIsland> = [.{x:8,y:8,width:32,height:32,wrap:.Repeat}]
let images:Vec<std.bytes.Bytes> = [stone]
let made = rakt.spatial.atlas_mips(.{side:64,levels:4,gutter:8,space:.Srgb},islands.view_of(),images.view_of())
```

1. Pass one tightly packed RGBA8 image per island, in the same order. `x` and `y` place the content. The gutter lies outside it.
2. Choose `.Srgb` for color and `.Linear` for normals, roughness and other data. Alpha is linear in both. Color is weighted by alpha, so hidden color in clear texels cannot tint an edge. Data channels are averaged independently.
3. The atlas side is a power of two up to 4096. Positions, sizes and the gutter must be multiples of 2^(levels-1). Gutters may touch but not overlap. Four levels need a gutter of at least 8.
4. On success the atlas owns packed RGBA8 levels, largest first, with a side and byte offset each. The same input always gives the same bytes.

Errors are `atlas_side`, `atlas_levels`, `atlas_gutter`, `atlas_islands`, `island_alignment`, `island_bounds`, `island_overlap`, `cutout_side`, `island_images`, `island_bytes` and `cutout_mask`.

### Cutouts

Set `cutoff` from 1 through 255 on a square power-of-two island. Its alpha then comes from the existing [`cutout_mips`](cutout.md), run on that island alone, so leaves keep their coverage and neighbors cannot change it. The default of zero filters alpha normally. The shader must use the same cutoff.

### Sampling

`atlas_uv` turns an island's own UV into atlas UV, including negative values. A shader must do the same per pixel and take gradients or the level from the UV **before** wrapping, because the wrapped value jumps at a repeat seam. Limit the sampler to the last level in the chain. `atlas_sample` is a CPU reference for one bilinear sample at one level. Invalid input returns `None`.

## Residency and Metal

Use [plan_atlas](../engine/atlas_budget.blood) with an atlas from the cooker. Set `visible_px` and `predicted_px` to the current and anticipated width of the full atlas in screen pixels. For example, a 32-texel tile from a 128-wide sheet covering 16 pixels needs 64 atlas pixels. Take the highest demand across visible tiles and axes. The planner chooses the coarsest level that still meets that demand, then fits the full remaining chain to the two byte limits.

Start with `resident_first: .None`. Call [upload_atlas](../platform/device.blood) with the chosen `first` only when `upload_bytes` is positive. Update `resident_first` only after success. A zero-byte choice reuses the old handle. A missing choice means no valid suffix fits these limits. Load at least the coarsest level before drawing. Reset residency when changing assets.

The device binds the suffix to geometry fragment texture slot 1 as RGBA8Unorm_sRGB or RGBA8Unorm. Level zero is the chosen first mip. The added Metal selector `setMipmapLevelCount:` limits access to initialized levels. A refused upload preserves the last valid texture.

Run `blood run rakt.bench -- --metal` on Apple Silicon. The [Prism probe](../examples/consumer/prism/atlas_gpu.blood) tests both formats and all three wrapping modes at 64 × 64 and 128 × 128. A 5,120-byte prefetch loads levels 2 and 3. A jump to full demand with zero transfer retains that suffix. An 87,040-byte replacement restores all four levels. The [shader](../examples/consumer/prism/atlas.metal) quantizes red and blue to tolerate filter rounding and marks any positive green contamination. All 96 PNGs must match the CPU reference, covering 983,040 pixels.

## Limits

- Replacement copies a whole suffix synchronously. The budgets track logical texel bytes. Account separately for device alignment, staging, the old allocation during replacement and in-flight draws. Asynchronous paging and stall measurements remain open.
- The GPU probe uses explicit levels. Procedural gradients and anisotropic footprints that reach beyond a one-texel gutter still need tests.
- The chain stops at the requested level. Distant surfaces below it can shimmer. More levels need wider gutters.
- Every level is a box average of the original texels. Work grows with texels times levels. Cook ahead of time, not per frame.
- Normal maps are averaged but not renormalized. Do that in the shader.
- The caller places islands. There is no packer or compressed format.
