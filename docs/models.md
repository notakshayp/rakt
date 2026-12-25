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

## Check it

The **Model import** row in the [shared suite](benchmarks.md) loads the [four models](../examples/consumer/prism/gltf) as JSON, wraps the same data as GLB and requires equal results. It compares 34 poses with [numbers from three.js 0.170.0](../examples/consumer/prism/gltf/reference.json): node transforms, bounds and every seventh point. The largest difference was 0.00000015 m, and the check allows 0.00001 m. In nine pictures, 305 of 518,400 pixels differed by more than two of 255 color steps. The check allows 0.5% of pixels.

It also damages each GLB in 400 fixed ways. Every file must give a scene or a named issue. In an exported SDK:

```sh
blood run importcheck.main --release
```

The Khronos validator 2.0.0-dev.3.10 found no errors in the models or the GLB files. It warned once that Blender keeps a skinned mesh below its rig. The format ignores that parent, and so does Rakt.

Both pictures use one flat color per triangle, so they check shape, motion, camera and material color. They do not check textures or lighting. three.js skins normals differently, so skinned and morphed normals are not compared. Drawing imported materials on Metal is not connected yet.

All four models are original and use the repository's [license](../LICENSE).
