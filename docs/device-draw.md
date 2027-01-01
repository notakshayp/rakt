# Draw commands from the device

[World and views](../engine/draw_choices.blood) · [Shared kernels](../engine/draw_kernels.blood) · [Resource table](../engine/draw_catalog.blood) · [Independent game](../examples/consumer/prism/mural.blood) · [Benchmark](../bench/draw_choices.blood)

A mountain sunset made of 400 × 250 individual tiles tests whether all 100,000 objects make it to the screen. Each occupies exactly 16 pixels. The game computes the expected identity, surface sample and reverse depth of every pixel directly from its coordinates. The device must draw the same sunset with two meshes per model, twenty materials and two shared textures.

| CPU reference | Device commands on Vulkan |
| --- | --- |
| ![Sunset computed tile by tile](evidence/mural-camera-cpu.png) | ![Sunset drawn by indirect commands](evidence/mural-camera-device.png) |

## Run the game

Use Blood 0.0.19, a Vulkan 1.3 loader and driver with buffer device addresses, dynamic rendering and timestamps, the Vulkan development library and Khronos validation layer, and `glslangValidator`. A software driver such as Mesa lavapipe works. A window is unnecessary. Export from a committed checkout.

```sh
set -e
stage=$(mktemp -d)
git archive HEAD examples/consumer | tar -xf - -C "$stage"
game="$stage/examples/consumer"
git archive HEAD LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal | tar -xf - -C "$game/kit"
cd "$game"
blood check
blood test
blood run shadecheck.main --release -- draw --pictures
for scene in mural-camera mural-shadow mural-reflection draw-street draw-hill; do
    cmp "prism-results/shade/$scene-cpu.png" "prism-results/shade/$scene-device.png"
done
```

Expect `ok` and `mural.fallback` to be true, three views with 100,000 visible IDs each, and zero wrong items, pixel differences, direct draw mismatches or validation complaints. The [shared suite](benchmarks.md) runs the same check without the image files in **Device-written draw commands on Vulkan**. Its report retains the raw times and verifies each p95. Missing Vulkan prerequisites produce a skip. Use `blood run shadewrite.main` in the exported game to inspect the shared GLSL, HLSL and Metal compute sources.

## Build and submit

1. Use the ordinary [draw list](draw-list.md) to build the world. Prepare `draw_catalog` with a material index per model, RGB tints and packed RGB textures. Its single read-only table stores piece headers, positions and piece indices, material offsets and texels. The sample wraps local XY plus 0.5 and uses nearest sampling. There is no per-piece descriptor or vertex-buffer change.
2. Call `draw_rows` with the projection and current opaque inverse depth. Pass an empty depth slice when hiding is off. Keep the slot bounds, poses, cell order, levels and facing data resident. After world edits rebuild those rows. After a geometry change rebuild the catalog too. For a same-size lens change, try `draw_view` and upload just the planes and lens constants on success. If it returns false, the old view is intact. Rebuild with `draw_rows` at the new eye, replace all resident rows and use the CPU if that also fails. Changing the hiding mode needs a new depth layout and dispatch list. Replace depth for each new view that tests occlusion.
3. Follow the [game's encoder](../examples/consumer/shadecheck/indirect.blood). Test the frustum, reduce the depth minima when enabled, then decide visibility, detail, dither and facing. Keep uncertain boundaries visible. Count pieces in blocks of 256 live slots, prefix the counts in piece order, then scatter members in cell order. A range contains slot numbers and dither masks. The prefix pass also writes vertex count, instance count, first vertex and zero first instance for every piece. Empty groups have zero instances.
4. Order writes before dependent reads and indirect fetches. The [Vulkan example](../examples/consumer/vulkan/indirect.blood) reads those commands directly in one submission. It uses `vkGetPhysicalDeviceFeatures` to negotiate multi-draw, obeys the device count limit and uses a single command per `vkCmdDrawIndirect` call when needed. The shader looks up each piece's range and applies the same ordered dither in each view. The shadow test uses a light lens, a different far plane and depth. It checks the draw stage of a shadow pass, without computing lighting.
5. Read back only for an audit. Verify ranges with `commands_match`, recover the ordered groups with `unpack_groups` and compare with the CPU. For unsupported input or a missing device keep the ordinary CPU list and direct drawing. The separate [Grove trial](instances.md#apple-silicon-trial) exercises indexed indirect submission on Metal.

## Evidence and cost

Blood 0.0.19 release game, Linux x86-64, Mesa llvmpipe (LLVM 19.1.7, 256 bits) with validation. The camera, light and reflection each matched 1,600,000 pixels in RGB, ID and depth, with a depth tolerance of 1e-9. Forcing forty separate indirect calls matched another 1,600,000. Normal execution used one multi-draw call for forty commands, twenty nonempty. The camera selected 51,602 coarse and 48,398 fine tiles for 296,796 triangles.

The mural uses five compute dispatches, 3,141 workgroups, 15,274,992 bytes of scene buffers and 38,400,000 bytes for targets and readback. Camera and reflection writes take 276 bytes each. The light takes 308. The 36 timed views alternate after the four audits with no readback or growth in device storage. Recording starts before preparing the lens and ends after recording rendering. It excludes queue submission and waiting. Frame time includes both. Device timestamps cover work on the driver.

| Release run | Recording p95 (ms) | Device p95 (ms) | Blocking frame p95 (ms) |
| --- | ---: | ---: | ---: |
| Paired pictures | 0.484 | 270.685 | 272.253 |
| Repeat 1 | 0.861 | 398.096 | 399.702 |
| Repeat 2 | 0.404 | 263.407 | 263.973 |
| Repeat 3 | 0.517 | 349.522 | 362.905 |
| Boundary audit | 0.417 | 464.052 | 464.668 |
| Fractional origin check, loaded host | 2.758 | 418.304 | 450.398 |

Each p95 is the 35th sorted value. These software timings are sensitive to contention. An earlier development run recorded 2.584 ms p95. The MacBook Air target needs the separate host-through-commit trial on that hardware.

## A three-dimensional control

[The town](../examples/consumer/prism/borough_device.blood) tests 1,000 and 100,000 slots, a hole from a removal, street and hill views, with depth off and on. The game supplies an opaque depth prepass. Direct draws from CPU decisions and indirect draws from device decisions must agree on Vulkan. Independently, the CPU rasterizer paints both lists and compares all pixels including identity and depth. The images below show that second comparison.

| CPU selection | Device selection |
| --- | --- |
| ![Hill with CPU selection](evidence/draw-hill-cpu.png) | ![Hill with device selection](evidence/draw-hill-device.png) |

| 100,000 slots | Outside | Hidden | Emitted members | Blended | Nonempty groups | Triangles |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Street | 31,867 | 0 | 201,448 | 2,057 | 72 | 670,174 |
| Street with depth | 31,867 | 68,071 | 257 | 8 | 52 | 4,552 |
| Hill | 29,243 | 0 | 245,788 | 2,349 | 44 | 761,702 |
| Hill with depth | 29,243 | 6,769 | 224,359 | 1,715 | 44 | 710,198 |

All eight comparisons matched, 460,800 pixels per comparison method. The hill kept 16 more objects and 48 more members than the CPU when using depth. In these eight views only CPU-occluded objects produced extra members. The depth pyramid adds nine dispatches and 19,244 cells at 320 × 180. At 100,000 slots this brings the total to fourteen dispatches, 3,447 groups, 96 commands and 22,122,236 bytes of scene buffers. These totals exclude pipeline storage, compiler work and driver overhead.

## Moving the origin

The eye and each pose are relative to the eye used by `draw_rows`. Each coordinate has a float32 value and a second float32 value for the part lost on conversion. The three axis W components hold the pose remainders, keeping the stride at 80 bytes. The 112-byte view ends with the eye remainders. For facing and vertex placement, subtract the two high parts and the two low parts separately, then add the differences before transforming a vertex. Adding the two parts of each position first would lose the correction.

Bounds still use single precision. To limit their rounding error, `draw_view` measures the sum of the absolute X, Y and Z displacements from that original eye. It accepts up to 4,194,304 times the smaller of 0.0001 m and the effective near distance divided by 2,048. With a 0.25 m near plane the limit is 419.4304 m, so the 250 m light move reuses the whole scene. Consecutive small moves do not reset that distance. The guard limits error from moving the origin. Ordinary float32 projection and boundary tolerances still apply.

The [origin check](../examples/consumer/shadecheck/rebase.blood) runs after timing. A tile at Z = 16,777,217 m and an eye at 16,777,216 m round to the same float32 value from the old origin. The bounds exceed the reuse limit, so the check expects the update to fail. It draws once after rebuilding at the new eye and again after moving 2.5 m from a nearby origin. With hiding off, both draws must match the CPU slot, solid color and reverse depth 0.25 at all 32 × 32 pixels. In `mural.origin` expect `refused` to be true and both `rebuilt` and `reused` to equal 1,024.

The nine `clips` pairs compare fresh rows against a successful update from Z = 0. The new eye is at 256 m, 256.000010 m or 255.999993 m. A tile 1.199998 m ahead should cover the middle 26 × 26 pixels at far distances of 1.20 m and 1.21 m, then disappear at 1.199990 m. Every pair checks all 1,024 colors, IDs and depths against each other. It also checks coverage, tile color and reverse depth against the projected square. Both `wrong` and `changed` must be zero, including when the tile is just beyond the far plane.

## Moving cameras

Run `blood run shadecheck.main --release -- draw --route` in the same export to reproduce the [four-second replay](evidence/draw-route.mp4). The command renders ticks 0 through 23 on the street and again from the hill, writing paired `draw-route-N` captures in the shade output directory. The clip plays the two CPU rasterizations at 12 frames per second. It illustrates changes in selection and does not measure frame speed.

All 48 ordered lists retained every required item and matched color, object and depth at 2,764,800 pixels. Direct and indirect Vulkan also agreed across all 48 frames. Five conservative frustum candidates across four hill views passed the float32 boundary audit. The audit rechecks every rejecting plane in double precision, allowing a gap of at most 0.0001 m plus three parts per million of the absolute projected operands. Any larger gap, removed slot, dropped visible member or pixel mismatch fails the route. The original eight controls still require zero frustum extras.

## Limits

- Grouped drawing with adaptation off. Use the CPU for per-frame adaptive policy. Detail error must be in [0.000001, 1,000,000] pixels and blend in [0, 0.9]. Depth must be finite and between 0 and 1e12. Each axis is at most 4,096 pixels and the product at most 4,194,304.
- One to 131,072 slots, at least one live. Up to 128 models, eight levels per model, 64 pieces per level and 256 total. Pieces times the number of blocks must fit 60,000 counters. The worst adjacent pair of levels times the live count must fit 4,194,304 members.
- At most 1,048,576 vertices, 256 materials and 256 images of up to 2,048 × 2,048 each. The entire catalog is limited to 8,388,608 words. Malformed ranges, missing textures, inconsistent sizes and non-finite data fail preparation.
- The shared kernels use float32. Extra candidates near a depth boundary cost work. Images and the ordered CPU comparison guard against missing visible contributions. This test covers opaque meshes and dithered transitions. It has no alpha sorting or arbitrary material shader graphs.
