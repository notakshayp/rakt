# Draw streamed glTF surfaces

[Watch the studio lights move](evidence/ceramic-lights.mp4) over copper, porcelain, wet jade and a dark emissive sphere. The clip contains 60 original CPU frames at 640 × 360, played at 15 fps. All four materials use the same imported sphere mesh. The soft shadows below the spheres are painted into the studio backdrop.

| Base color and scalar roughness | All maps at full resolution |
| --- | --- |
| ![Base color control](evidence/ceramic-base.png) | ![CPU surface reference](evidence/ceramic-full.png) |
| **All maps with levels 4 and coarser** | **Software Vulkan at full resolution** |
| ![First resident mip 4](evidence/ceramic-coarse.png) | ![Vulkan lighting of the same visible receivers](evidence/ceramic-vulkan.png) |

## Put a material on screen

1. Import the [glTF scene](models.md#sample-an-imported-material). Pass a list of one-based material IDs to [`rakt.surface.cook_surfaces`](../engine/surface_stream.blood) with `USE_ALL_MAPS`. Slot numbers on draws follow the list starting at zero. The cooker accepts 1–64 slots, validates referenced resources and shares mip chains by image, role and addressing mode. Color and emission decode sRGB before bilinear filtering. A packed ORM texture supplies red for occlusion, green for roughness and blue for metalness.
2. Call [`mapped_part`](../engine/surface_draw.blood) with the set, slot, imported part and its glTF world transform. The engine handles the Z convention, inverse-transpose normals, mirrored instances and authored tangent signs. If a normal map has no tangents it builds per-triangle tangents from the corresponding UV set. Degenerate charts in that fallback need authored tangents. Two UV sets, independent transforms and separate mirror, repeat or clamp modes are supported. Objects need to be static opaque lit triangles. The mapped entry rejects skinning, morph targets, vertex colors and inconsistent per-triangle handedness.
3. Use [`rakt.mac.open_mapped_scene`](../platform/scene.blood) with the stock [scene source](../platform/scene.metal) and the [ordinary scene setup](metal-consumer.md#use-the-public-api). Bind the standard atlas and opacity map for ordinary draws and shadow depth. Use `stream_surfaces(mut renderer,set,first,lights,byte_limit)` with the first resident mip, ambient RGB, exposure and up to eight directional beams pointing toward the lights. Call `upload_mapped_chunk` for each part. Ordinary chunks keep their original pipeline.
4. Call `capture_scene`, `present_scene` or `queue_scene` as usual. To upgrade or trim the maps, call `stream_surfaces` again with a different first level. A missing referenced file, malformed mesh or rejected replacement must leave existing draws intact. Remove the meshes before `remove_surfaces`. Renderer shutdown releases all remaining resources.

Build the mesh with its normal map enabled if the material may use it later. The mesh records which UV set supplied the tangent frame. Material changes can turn that map off and on again while the source stays the same. A mesh built without a normal map has no verified frame, even when the file supplies tangents. Changing the source or adding a normal map to that mesh requires a rebuild. Call `mapped_part` with the new set, then replace the old mesh before switching the table if both layouts fit. Otherwise retire the affected meshes first. A failed upload returns `mapped_slot` and an incompatible table returns `mapped_in_use`. Both leave the existing draw intact.

The [shared shader](../engine/surface_shader.blood) chooses the nearest mip using the larger transformed UV derivative in chart texels, before wrapping. Each map clamps independently to its shortest dimension and resident range. Mirrored U and V fold the corresponding tangent components. Lighting follows [`rakt.surface.shade`](../engine/surface_light.blood), with ambient and emission added once, a GGX specular term and the existing exposure curve. The CPU derives perspective-correct inputs from original glTF corners. The shader derives its own mip levels and filters the packed texels.

Mapped solids write developed RGB and an alpha tag of 1/8 into the existing RGBA8 target. The resolve copies those pixels to avoid applying lighting twice. They participate in scene depth, mirror and camera passes. This path uses its own direct lighting and does not apply the legacy shadow factor, water treatment or a second sky exposure to mapped pixels. The wet material uses low roughness. The stages reuse existing Metal calls, including `newBufferWithBytes:length:options:`, `setVertexBuffer:offset:atIndex:` and `setFragmentBuffer:offset:atIndex:`. No new native symbols are required.

## Residency and costs

The cooker orders levels from coarsest to finest. Complete prefixes can be bound independently. A texture pool may contain at most 64 MiB of RGBA8 data so its texel offsets fit exactly in binary32. The CPU retains the original cooked sheets for the independent reference and a packed upload copy. The Metal byte limit covers the requested GPU texture prefix, descriptors and lights. It excludes CPU copies, driver overhead, scene targets, geometry and resources retained by outstanding commands. A residency change allocates a new immutable prefix and copies it in full. The old prefix stays valid for commands already submitted. Keep that temporary overlap in the budget. Rebinding identical inputs uploads zero bytes. Changing only the three lights copies 128 bytes.

| First resident mip | 7 | 4 | 2 | 1 | 0 |
| --- | ---: | ---: | ---: | ---: | ---: |
| Texture bytes | 384 | 28,544 | 458,624 | 1,834,880 | 7,339,904 |

The fixture contains 15,874 triangles. Index and position buffers use 327,832 bytes. Tangents, normals and the two UV sets add 412,032 bytes. The five-slot table uses 4,464 bytes including the sRGB lookup. The bare sixth material needs no texture bytes. Each enabled feature below uses the same positions, lights and camera at phase zero. Shared ORM storage counts once when both inputs are active.

| Enabled maps beyond base | Texture bytes | CPU pixels changed vs base | Software Vulkan median / p95 (ms) |
| --- | ---: | ---: | ---: |
| None | 4,194,240 | 0 | 19.932 / 27.755 |
| Normals | 5,592,320 | 52,115 | 20.258 / 24.676 |
| Metallic and roughness | 4,543,744 | 54,770 | 22.200 / 104.253 |
| Occlusion | 4,543,744 | 58,802 | 19.354 / 23.304 |
| Emission | 5,592,320 | 8,831 | 20.144 / 21.718 |
| All | 7,339,904 | 58,854 | 23.542 / 28.540 |

The [CPU report](evidence/ceramic-cpu.json) and [six Vulkan trials](evidence/ceramic-vulkan.json) come from a shared Linux x86-64 host with Blood 0.0.19 in release mode, AMD EPYC 7763 and Mesa llvmpipe with LLVM 19.1.7. Vulkan used two software workers and two logical CPUs. Each trial keeps the first dispatch separate, then measures seven warm dispatches per variant. The table uses three trials after the concurrent build load eased. The median and p95 are the 11th and 20th of 21 sorted warm samples. Each sample includes dispatch barriers and excludes shader compilation, uploads, rasterization and presentation.

Contention was substantial. During concurrent builds, the same two-worker full variant measured 27.548 / 249.883 ms. The first base dispatch in that group took 2.386 s. An earlier default-worker pass measured 16.958 / 20.251 ms for all maps. Isolated rows measure the entire variant. Host contention and cache state preclude attributing small differences to individual features or estimating physical GPU speed.

## Run it

From a committed checkout with Blood 0.0.19, run `blood run rakt.bench`. The [shared suite](benchmarks.md) keeps the portable, software Vulkan, physical Vulkan and Metal results separate. For the standalone fixture, start at the repository root.

```sh
set -e
stage=$(mktemp -d)
git archive HEAD examples/consumer | tar -xf - -C "$stage"
root="$stage/examples/consumer"
git archive HEAD LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal | tar -xf - -C "$root/kit"
cd "$root"
blood run prism.ceramics --release
blood run prism.ceramics --release -- --film
```

[Prism](../examples/consumer/prism/ceramics.blood) creates the glTF input and PNG resources. Its [CPU comparison](../examples/consumer/prism/ceramics_reference.blood) saves ten images in `prism-results/ceramics`. Expect all four feature controls to change the image, distinct lighting at phases 0, 20 and 40, and a separate `film` directory for the optional animation. In the full run 52,346 sphere samples were on mirrored tiles. All 2,930 grazing samples chose coarser normal levels. The deliberately missing image and one-byte-short budgets were refused.

For [Vulkan](../examples/consumer/shadecheck/ceramics.blood), install Vulkan 1.3 headers, validation layers and glslangValidator, then run `blood run shadecheck.main --release -- ceramics` in the export. The check requires all normal mip indices to match and every channel to be within one RGB code. Two extra submissions check recovery outside the timed samples. The first simulates a fence timeout and a failed idle wait after a real dispatch. The check records both errors, waits for actual completion, then submits again using the same buffers. Both dispatches must overwrite an invalid value in the final receiver. Across ten images on the software device, 103 of 2,304,000 pixels differed by one code, none by more, and all mip choices matched. The validation log was empty. Peak bound storage including the reference inputs and result buffer was 33,149,300 bytes.

For the [live test](../examples/consumer/prism/ceramics_metal.blood), use `blood run rakt.bench -- --metal` at the repository root on an Apple Silicon desktop, or run only the gallery from the export.

```sh
cd "$root"
mkdir -p Ceramics.app/Contents/MacOS Ceramics.app/Contents/Resources
cp prism/Info.plist Ceramics.app/Contents/
cp kit/platform/scene.metal Ceramics.app/Contents/Resources/
echo yes > Ceramics.app/Contents/Resources/ceramic-check.txt
blood build prism.main -o Ceramics.app/Contents/MacOS/prism
codesign --force --sign - Ceramics.app
codesign --verify --strict Ceramics.app
open -n -W Ceramics.app
cat prism-results/ceramic-metal.json
```

Expect ten CPU and Metal pairs and eight presentations per pair, with one warm-up and seven recorded GPU times. A wrong pixel has any channel more than two codes from reference. The limits are 1% of each sphere or backdrop and 0.1% of all sphere interiors. The test rejects removal or an incompatible replacement while meshes refer to those slots. It also tries a stale tangent frame in both binding orders, checks that the previous table still needs zero upload bytes, and repeats with a rebuilt mesh. Physical Metal and physical Vulkan results remain pending.
