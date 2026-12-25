# Compressed assets

[Textures](../engine/squash.blood) · [Reader](../engine/squash_read.blood) · [Meshes](../engine/squash_mesh.blood) · [Example](../examples/consumer/prism/cooking.blood) · [Check](../bench/cooking.blood)

`rakt.squash` makes textures and meshes smaller on disk and on the GPU. Textures stay compressed while they are drawn.

![A brick wall drawn from plain, ASTC and BC maps](evidence/compression.png)

From left to right: plain maps, ASTC and BC. The upper row shows one corner eight times larger. This is a CPU view.

## Textures

1. Read a PNG with `rakt.assets.png_pixels`. Any rectangle up to 16,384 texels a side works.
2. Pick a form with `suited`. It chooses by use and by platform.
3. `cook` builds the smaller levels and compresses all of them. Colors average as light, and normals keep their length.
4. `save` and `load` handle files. A damaged file is refused.

| Use | Apple | Desktop | Bits a texel |
| --- | --- | --- | ---: |
| `Color`, `Linear` | ASTC 4×4 | BC7 | 8 |
| `Normal`, two channels | ASTC 4×4, X in red and Y in alpha | BC5 | 8 |
| `Mask`, one channel | ASTC 4×4 | BC4 | 8 or 4 |

Work out a normal's Z in the shader: `z = sqrt(1 - x*x - y*y)`. `open_level` is the CPU reference for all forms.

## Meshes

`slim` stores a vertex in 12 bytes: 16 bits for each axis within the mesh's own box, two bytes for the normal and four for the texture place. It also reorders triangles so that the GPU reuses more vertices. `save_mesh` and `load_mesh` handle files.

`shrink` and `grow` pack any list of equal records without loss. Use them for [mesh pages](mesh-pages.md). The unpacked page is identical, so its checksum still holds.

## Check it

The **Compressed assets** row in the [shared suite](benchmarks.md) compares every result with its source. In an exported SDK:

```sh
blood run cookcheck.main --release
```

| Map, 1,024×512 with all levels | Memory | Disk | Error | Load |
| --- | ---: | ---: | ---: | ---: |
| Color, plain | 2,796 KB | 1,100 KB | | 3.1 ms |
| Color, ASTC | 699 KB | 460 KB | 47.1 dB | 1.0 ms |
| Color, BC7 | 699 KB | 540 KB | 53.4 dB | 1.3 ms |
| Normal, ASTC | 699 KB | 491 KB | 0.75° on average | 1.2 ms |
| Normal, BC5 | 699 KB | 623 KB | 0.55° on average | 1.6 ms |
| Roughness, ASTC | 699 KB | 408 KB | 61.7 dB | 1.0 ms |
| Roughness, BC4 | 350 KB | 254 KB | 49.9 dB | 0.7 ms |

Plain maps use four bytes a texel and the same file compression. A 300×180 cut-out leaf reaches 41.5 dB in ASTC and 44.0 dB in BC7.

| Model | Plain memory | Slim memory | Slim file | Largest shift | Largest turn |
| --- | ---: | ---: | ---: | ---: | ---: |
| Figure, 336 vertices | 13,824 B | 5,568 B | 804 B | 0.02 mm | 0.45° |
| Walker, 104 vertices | 5,632 B | 2,400 B | 620 B | 0.02 mm | 0.12° |
| Dug hillside, 771 vertices | 38,544 B | 14,676 B | 6,589 B | 0.05 mm | 0.55° |

The 44 streaming pages of one Prism model take 60,736 bytes instead of 169,720 and unpack to the same bytes.

Reading one texel on the CPU takes 40 to 720 ns, because it opens a whole block, compared with 3 ns for plain maps. That is for tools only. Compressing the color map takes 0.16 s for ASTC and 0.9 s for BC7. Times are from one core of a shared Linux x86-64 virtual machine.

During development, an independent decoder read all six compressed forms and agreed with `open_level` on every texel, including pure noise.

## Limits

- Loading these textures with Metal and timing GPU reads are not done.
- The reader opens only the block kinds that `cook` writes, not every ASTC or BC7 file.
- ASTC blocks are always 4×4. Larger blocks would be smaller and rougher.
- Edges between unrelated colors with changing transparency are the hardest case. A test pattern made of them stays near 28 dB in ASTC and 33 dB in BC7.
- Slim meshes do not include tangents, colors or skin weights.
