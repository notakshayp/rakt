# Import models

[Importer](../engine/gltf.blood) · [Poses and transforms](../engine/gltf_scene.blood) · [Example](../examples/consumer/prism/imports.blood) · [Check](../bench/imports.blood)

`rakt.gltf` reads glTF 2.0 files, the format Blender and most model libraries export. It accepts `.glb` files, and `.gltf` documents with embedded or separate data.

![Nine poses of four models. Rakt is the top row of each pair and three.js the bottom row.](evidence/import-match.png)

In each pair Rakt is on top and [three.js](https://threejs.org) below. The figure in the last pair was exported by Blender 4.2 with its default settings.

## Load and pose a model

```blood
let .Ok(scene) = rakt.gltf.import(bytes,files.view_of(),.{}) else { return .None }
let pose = rakt.gltf.rest(scene)
let _ = rakt.gltf.animate(scene,1,seconds,mut pose)
let bones = rakt.gltf.world(scene,pose)
let part = rakt.gltf.surface(scene,node,0,pose,bones.view_of()) ?? return .None
```

1. Read the file yourself and pass its bytes. For separate files, pass one `Resource` per URI exactly as the document spells it. The importer never opens a path or address.
2. `import` returns a `Scene` or an `Issue`. An issue has a `code` and the place in the document, such as `unsupported_mode` at `meshes/0/primitives/2/mode`. Nothing partial is returned.
3. Read `scene.notes`. It lists optional features that were skipped, such as `ignored_extension`.
4. Every index in a `Scene` starts at 1. Zero means none. `shown` tells which nodes the chosen scene contains.
5. `surface` applies morph targets, then the skin or the node, and returns world positions and normals. It is a CPU reference. When `flipped` is true, the node is mirrored and front faces turn the other way.
6. glTF looks along -Z and Rakt along +Z. Pass drawn points through `facing`. `view` turns a perspective camera node into a Rakt camera.

## Sample an imported material

For [#164](https://github.com/notakshayp/rakt/issues/164), pass the scene and the primitive's one-based material ID to [`rakt.surface.from_gltf`](../engine/surface_gltf.blood). It cooks the referenced PNGs into resident mip chains. Identical image, U and V address modes and role share storage within a material. `mapped_bytes` counts the RGBA8 bytes including gutters at every level. It excludes encoded files and metadata.

Call `mapped_sample` with the cooked surface, interpolated UVs in set order and a mip index. Each map uses its own transform, one bilinear lookup and a level clamped to its last mip. Pass the resulting sample to `rakt.surface.shade` with one tangent-space light. Base color and emission use sRGB, while tangent normals and occlusion, roughness and metalness use linear channels. Missing slots use glTF defaults. Missing referenced bytes or UVs reject the operation.

This CPU path covers opaque lit materials and [PNGs](#png-pictures) with power-of-two dimensions up to 1,024 pixels per side. Rectangular charts keep their aspect ratio and stop the mip chain when the short edge reaches one texel. Each axis independently supports clamp, repeat and mirrored repeat. Nearest magnification is unsupported. Use an explicit mip index regardless of the minification filter. The Metal scene tables also carry both address modes for albedo, roughness and cutout charts. For imported normal, metallic-roughness, occlusion and emissive maps on live opaque meshes, follow [Ceramics](mapped-scene.md).

Run `blood run yard.mapped_banner` in the [exported consumer](visibility.md), or `blood run rakt.bench` at the root. [Yard](../examples/consumer/yard/mapped.blood) imports its skinned banner with five map uses sharing three 8 × 8 images. Check the normal across a mirrored tile at mip 3, missing resources, the neutral material and emission in darkness. Expect 16,320 bytes and `[600000,400000,300000,107930]` in parts per million for occlusion, roughness, metalness and red emission.

Run `blood run yard.rectangular_banner` in the same export to replace only the packed ORM image with an 8 × 4 chart. The chart has three levels, ending at 2 × 1. The finest texel and the two last-level texels report distinct AO, roughness and metalness values. Sampling the repeated tile with a larger mip index clamps to the last level. Before the rectangular cook, the imported material was rejected. The three shared chains now occupy 12,224 bytes.

```json
{"ok":true,"orm":[8,4],"bytes":12224,"ppm":[[500000,200000,150000],[600000,300000,300000],[800000,400000,600000]]}
```

Run `blood run yard.mixed_wrap_banner` for a normal map with mirrored U and clamped V. It samples mip 3 inside the chart and once past each edge. Only the U sample flips the tangent X sign. This command measures the CPU sample. The shared suite separately checks compilation of the SDK scene shader on macOS.

```json
{"ok":true,"wrap":["mirror","clamp"],"normal_xy_ppm":[[339809,233770],[-339809,233770],[339809,233770]]}
```

## What it reads

| Part | Read |
| --- | --- |
| Structure | Node hierarchy, matrices or position, rotation and scale, mirrored and uneven scale, several roots |
| Geometry | Any number of primitives, triangle lists, strips and fans, 8, 16 and 32-bit indices, normalized and sparse data. Parts without normals get flat ones. |
| Attributes | Positions, normals, tangents, two UV sets, one color set, four joints and weights |
| Motion | Several clips with step, linear and cubic keys for position, rotation, scale and morph weights |
| Materials | Metallic-roughness factors and textures, normal, occlusion and emissive maps, alpha modes, double sided, unlit, emissive strength and texture transforms |
| Images | PNG and JPEG bytes and sampler settings. Decoding is a separate step. |
| Scene | Perspective and orthographic cameras, directional, point and spot lights |

It refuses points and lines, more than four joints per vertex, a third texture coordinate set used by a material, and any other required extension, including Draco, Meshopt and KTX2. Export without compression.

`Limits` caps the document, buffers, nodes, vertices, indices and animation numbers. The caps count across the whole file, so a small file cannot ask for unlimited memory.

## PNG pictures

`rakt.assets.png_pixels(bytes,most)` returns RGBA8 rows for a picture of any size up to `most` pixels per side. It is part of [#338](https://github.com/notakshayp/rakt/issues/338).

| PNG color type | Result |
| --- | --- |
| Gray | The value fills red, green and blue. Alpha is 255. |
| Gray with alpha | The same, with the file's alpha |
| RGB and RGBA | Unchanged |
| Palette | The color from the table, with the alpha from `tRNS` when present |

Every type is read with 8 bits per channel. Gray and palette files may also use 1, 2 or 4 bits per pixel, which image compressors often pick for icons and masks. Gray values are then spread over 0 to 255, so 4-bit 15 becomes 255. Table colors past what the bits can reach are ignored.

The caller gets no picture, and no reason, for 16 bits per channel, interlacing, a transparent color key in a gray or RGB file, a palette suggested in an RGB or RGBA file, a missing, repeated or misplaced palette, and an index outside the palette. Picture data split by another chunk, a chunk name that is not four letters and bytes after the end of the file are refused too. Some other readers accept suggested palettes and trailing bytes.

In an exported SDK, `blood run pngcheck.main --release` reads [ten pictures](../examples/consumer/pngcheck/pictures), eight written by Pillow 13.0.0 and two by Netpbm 11.5.2, and compares a checksum of all pixels with Pillow's own decoding. It then changes one byte in 4,000 copies, repairs their CRC, and cuts each file at every length. Each damaged copy must give a picture or a refusal. Another 4,000 copies, all different, have one byte changed in the unpacked rows, which reaches the filters and the palette. They must give the same pixels as Pillow, or a refusal for a bad filter or index. Every cut file must be refused.

## Check it

The **Model import** row in the [shared suite](benchmarks.md) loads the [four models](../examples/consumer/prism/gltf) as JSON, wraps the same data as GLB and requires equal results. It compares 34 poses with [numbers from three.js 0.170.0](../examples/consumer/prism/gltf/reference.json): node transforms, bounds and every seventh point. The largest difference was 0.00000015 m, and the check allows 0.00001 m. In nine pictures, 305 of 518,400 pixels differed by more than two of 255 color steps. The check allows 0.5% of pixels.

It also damages each GLB in 400 fixed ways. Every file must give a scene or a named issue. In an exported SDK:

```sh
blood run importcheck.main --release
```

The Khronos validator 2.0.0-dev.3.10 found no errors in the models or the GLB files. It warned once that Blender keeps a skinned mesh below its rig. The format ignores that parent, and so does Rakt.

Both pictures use one flat color per triangle, so they check shape, motion, camera and material color. They do not check textures or lighting. three.js skins normals differently, so skinned and morphed normals are not compared. Drawing imported materials on Metal is not connected yet.

All four models are original and use the repository's [license](../LICENSE).
