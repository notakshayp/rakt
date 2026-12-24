# Boulder 01

[Poly Haven Boulder 01](https://polyhaven.com/a/boulder_01) is a [CC0 asset](https://polyhaven.com/license). The [Alpine Scans manifest](../../../docs/evidence/alpine-scans-assets.json) lists both source files. Use the original mesh and glTF together.

| Source | Bytes | MD5 |
| --- | ---: | --- |
| [boulder_01_1k.gltf](https://dl.polyhaven.org/file/ph-assets/Models/gltf/1k/boulder_01/boulder_01_1k.gltf) | 2773 | `26e2eef4a1f68c9557c65cd375b21d6c` |
| [boulder_01.bin](https://dl.polyhaven.org/file/ph-assets/Models/gltf/8k/boulder_01/boulder_01.bin) | 2938808 | `27a19fa031d8b4c3a09261f19c444dc5` |

To reproduce the geometry export, download and verify these two files against the manifest. Place them in the standalone consumer's root. Run `blood run alpine_scans.boulder`. The [importer](boulder.blood) extracts all positions and triangle indices of primitive zero in mesh zero, without transforms or materials.

The JSON file stores the BLD1 payload as base64. The payload contains a four-byte magic, two little-endian u32 counts for vertices and indices, XYZ triples as little-endian float32, then the indices as little-endian u32.

The [checked-in scan](../prism/boulder.json) contains 67,042 original positions and 66,122 triangles, 1,597,980 bytes with CRC32 1698615490. Both source checksums and the export counts are recorded in the [Linux import run](https://github.com/notakshayp/rakt/actions/runs/51519224890/job/159218788165). Compare a fresh export with `cmp boulder.json prism/boulder.json`. The benchmark uses the repository copy offline.
