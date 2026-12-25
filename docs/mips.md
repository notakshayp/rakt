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
2. Choose `role:.Color` with `space:.Srgb` or `.Tangent` and `.Mask` with `.Linear`. The default `.Generic` accepts either space for custom payloads. Alpha is linear in both. Color is weighted by alpha, so hidden color in clear texels cannot tint an edge. Data channels are averaged independently.
3. The atlas side is a power of two up to 4096. Positions, sizes and the gutter must be multiples of 2^(levels-1). Gutters may touch but not overlap. Four levels need a gutter of at least 8.
4. On success the atlas owns packed RGBA8 levels, largest first, with a side and byte offset each. The same input always gives the same bytes.

Errors are `atlas_side`, `atlas_levels`, `atlas_gutter`, `atlas_islands`, `island_alignment`, `island_bounds`, `island_overlap`, `cutout_side`, `island_images`, `island_bytes` and `cutout_mask`.

Typed sheets reject incompatible spaces with `atlas_space`. Use `tangent_sign:1` for positive Y or `-1` for an inverted green channel on a tangent island. Other signs and an inverted channel on other roles return `tangent_sign`. Each tangent level normalizes the average vector before filling its gutters. Near-zero vectors use +Z.

Run [`check_material`](../engine/atlas_material.blood) on imported cooked data before using it. It checks layout, each padded edge and corner against the declared wrap mode, passing alpha counts relative to the base level, and unit-length normals within 0.014 squared-length error after byte rounding. Its results are an empty string on success or `atlas_layout`, `atlas_padding`, `atlas_coverage` or `atlas_normal_length`. Keep this full scan outside the draw loop.

### Cutouts

Set `cutoff` from 1 through 255 on a square power-of-two island. Its alpha then comes from the existing [`cutout_mips`](cutout.md), run on that island alone, so leaves keep their coverage and neighbors cannot change it. The default of zero filters alpha normally. The shader must use the same cutoff.

### Sampling

`atlas_uv` turns an island's own UV into atlas UV, including negative values. A shader must do the same per pixel and take gradients or the level from the UV **before** wrapping, because the wrapped value jumps at a repeat seam. Limit the sampler to the last level in the chain. `atlas_sample` is a CPU reference for one bilinear sample at one level. Invalid input returns `None`.

For a procedural warp, compute the warped coordinates first, then pass their `dfdx` and `dfdy` to [`rakt::atlas_filter`](../engine/atlas_filter.metal). Supply origin and extent in texels at the **resident** base, with mode 0 for clamp, 1 for repeat or 2 for mirror. The shader chooses the nearest mip from the largest gradient length in texels and takes one bilinear sample. The Metal and Blood `atlas_normal` helpers apply the source convention and the sign of each mirrored axis, then normalize after filtering.

## Residency and Metal

Use [plan_atlas](../engine/atlas_budget.blood) with an atlas from the cooker. Set `visible_px` and `predicted_px` to the current and anticipated width of the full atlas in screen pixels. For example, a 32-texel tile from a 128-wide sheet covering 16 pixels needs 64 atlas pixels. Take the highest demand across visible tiles and axes. The planner chooses the coarsest level that still meets that demand, then fits the full remaining chain to the two byte limits.

Use `atlas_footprint` for a projected width, height and number of repeats along each axis. For a bounding sphere, `demand_atlas` projects it with the current and anticipated cameras and accumulates both maxima. Reset those maxima to zero before walking the draws each frame. Motion prediction belongs to the game.

1. Start with `resident_first: .None`. Before drawing, load the first planned suffix once with [`upload_atlas`](../platform/device.blood). Set `resident_first` only on success. Reset residency when changing assets.
2. Pass the current resident level to the next plan. A zero-byte choice keeps the old handle. A missing choice means no valid suffix fits. When the choice needs an upload, call `queue_atlas(mut g,sheet,choice.first,transfer_limit,peak_limit)`. The peak limit must cover current resident bytes plus twice the new suffix bytes for staging and the private texture.
3. On an empty result string, keep drawing and call `poll_atlas(mut g)` once per tick. `.Ok(.None)` leaves the fallback active. On `.Ok(.Some(receipt))`, the texture and any scene island table have switched together. Update `resident_first` to `receipt.first`. An error leaves the previous binding intact.

The transfer uses a separate Metal command queue. Neither submission nor polling waits for GPU completion. `atlas_fallback_required`, `atlas_budget` and `atlas_busy` reject a missing fallback, excess bytes or competing replacement. Shutdown releases pending handles. Metal retains encoded resources through completion. The new Cocoa binding `blit_level` uses `copyFromBuffer:sourceOffset:sourceBytesPerRow:sourceBytesPerImage:sourceSize:toTexture:destinationSlice:destinationLevel:destinationOrigin:` on the blit encoder. Both manifests declare this selector.

The device binds the suffix to geometry fragment texture slot 1 as RGBA8Unorm_sRGB or RGBA8Unorm. Level zero is the chosen first mip. The added Metal selector `setMipmapLevelCount:` limits access to initialized levels. A refused upload preserves the last valid texture.

Run `blood run rakt.bench -- --metal` on Apple Silicon. The [Prism probe](../examples/consumer/prism/atlas_gpu.blood) tests both formats and all three wrapping modes at 64 × 64 and 128 × 128. A 5,120-byte prefetch loads levels 2 and 3. A jump to full demand with zero transfer retains that suffix. An 87,040-byte replacement restores all four levels. The [shader](../examples/consumer/prism/atlas.metal) quantizes red and blue to tolerate filter rounding and marks any positive green contamination. All 96 PNGs must match the CPU reference, covering 983,040 pixels.

## Traversal and transfer measurements

From the [standalone export](metal-consumer.md#check-assets-before-opening-metal), run `blood run prism.traversal` inside the consumer. The portable check covers both typed sheets, mirrored axes, prefetch and a zero-transfer jump.

```json
{"ok":true,"upload_bytes":[1024,21504,0,349184],"first":[4,2,2,0],"fallback":true}
```

The shared Metal suite runs the same [Prism route](../examples/consumer/prism/traverse_gpu.blood). To isolate it, run these commands from the exported consumer on Apple Silicon.

```sh
mkdir -p Traverse.app/Contents/MacOS Traverse.app/Contents/Resources
cp prism/Info.plist Traverse.app/Contents/
cp kit/engine/atlas_filter.metal prism/traverse.metal Traverse.app/Contents/Resources/
printf yes > Traverse.app/Contents/Resources/traversal-check.txt
blood build prism.main -o Traverse.app/Contents/MacOS/prism
codesign --force --sign - Traverse.app
codesign --verify --strict Traverse.app
open -n -W Traverse.app
cat prism-results/traversal.json
```

The [game shader](../examples/consumer/prism/traverse.metal) puts an oblique checker and cutout leaves above repeated and mirrored warped stone. The panels below show the same view at the jump and after promotion.

| Coarse fallback | Full chain |
| --- | --- |
| ![Checker, leaves and stone at level two](evidence/mip-color-320-fallback.png) | ![Checker, leaves and stone after promotion](evidence/mip-color-320.png) |
| ![Coarse tangent normals](evidence/mip-normal-320-fallback.png) | ![Promoted tangent normals](evidence/mip-normal-320.png) |

On an Apple M5 with Blood 0.0.19, the [raw report](evidence/mip-traversal.json) covers three UV offsets at each of three resident levels, for two formats and two sizes. The check compares each sample with four independently wrapped reads that bypass the gutters at the selected mip. Zero of 2,304,000 samples exceeded 0.015 error in any channel. The tangent check found zero sign or length errors. Taking derivatives after folding chose the wrong level 97,866 times.

| View | Mean fallback error per RGB byte | Largest error after promotion |
| --- | ---: | ---: |
| Color 160 × 160 | 5.719 | 0 |
| Color 320 × 320 | 12.150 | 0 |
| Normal 160 × 160 | 0.632 | 0 |
| Normal 320 × 320 | 1.098 | 0 |

Each run starts with 1,024 bytes at level 4. Prefetch for a tile growing from 4 to 16 pixels loads 21,504 bytes at level 2 with a 44,032-byte peak. A teleport to 64 pixels transfers zero bytes. Restoring level 0 takes 349,184 bytes with a 719,872-byte peak. All ten draws between submission and publication matched the prior binding. The probe also exercises insufficient budgets, competing uploads and shutdown during transfer.

Across eight completed transfers, CPU submission including staging took 38,125–430,958 ns. GPU durations were 5–1,522 µs. The highest logical rate was 29,098,666,666 bytes/s for 349,184 bytes in 12 µs. This short sample gives no sustained bandwidth guarantee. Observed completion took 876,667–3,017,416 ns including intervening diagnostic draws, readback and polling. These are offscreen measurements. They do not measure live frame pacing.

The same setup repeated the [96 original atlas frames](evidence/mip-atlas.json) and [64 scene comparisons](evidence/mip-islands.json) with independent cutoffs, reflections and shadows. All eight saved scene images matched the [cutout captures](cutout.md#per-material-scene-masks) byte for byte. The 120 moving scene frames reused the geometry and material bindings.

## Limits

- One transfer replaces a whole mip suffix from cooked memory. File I/O and sparse residency are outside this API. See [streaming from disk](residency.md). Size the transfer budget to cap CPU staging work.
- Peak accounting covers logical texel and staging bytes. Account separately for driver alignment, scene records and resources retained by earlier in-flight draws.
- The sampler is bilinear within one level. Larger anisotropic footprints can extend past the last gutter.
- The chain stops at the requested level. Distant surfaces below it can shimmer. More levels need wider gutters.
- Every level is a box average of the original texels. Work grows with texels times levels. Cook ahead of time, not per frame.
- The caller places islands. There is no packer or compressed format.
