# Import, cook and reload assets

Use [rakt.assets](../engine/asset_bank.blood) for one independently versioned model package per bank. The separate [Yard game](../examples/consumer/yard/banner.blood) draws the [banner](../examples/consumer/yard/banner.gltf.json) with [skeletal motion](motion.md) and a [surface material](surfaces.md), changes its color, loses a referenced file and recovers during play.

## Owner loop

1. Give each bank a unique, positive owner ID. Create `bank(owner,.Compact)` or `bank(owner,.Fast)`. Keep one owner per asset package and avoid reusing IDs while handles exist.
2. Build `Sources` from the glTF JSON, named external buffer bytes, named external PNG and a PCM recording. The game decides where to obtain those bytes. The engine compares both glTF URIs to the supplied names exactly and never follows a document path.
3. At a simulation boundary, call `reload(mut bank,sources)`. The owner hashes the supplied inputs, imports changed sources and cooks only changed records. Every candidate must validate before publication. Common errors include `model_reference`, `motion`, `texture`, `wav` and `asset_limit`. The live entries, revisions and source identities survive rejection.
4. Ask for `handle(bank,.Mesh)` or another kind from the table below. Handles carry an opaque owner, kind and generation. Query `kind`, `revision` or `valid` and obtain a replacement handle after an affected revision changes. A different bank, wrong expected kind or stale generation rejects a read. Unchanged entries retain their handles. Dropping the bank releases its pages.
5. Use `pages` and `page` for random access or `read` to reconstruct and verify the full content digest. Each page has an independent checksummed zlib stream with an exact expansion bound. Compact uses 4,096-byte input pages and compression level 9. Fast uses 16,384-byte pages and level 1. These are lossless CPU profiles. Call `color`, `material` and `motion` for typed runtime values.
6. Read `inspect` for the generation, page count, packed and raw byte counts, record revisions and cooked fingerprint. The fingerprint covers target profile, uncompressed content identities, page boundaries and compressed bytes. It omits owner identity and edit history so a fresh cook can match an edited package. `resident_bytes` counts live compressed payloads. Page metadata, temporary candidates and decoded game buffers contribute separately to process peak RSS.

| Change bit | Kind | Payload and dependencies |
| --- | --- | --- |
| 1 | Rig | Ordered motion joints |
| 2 | Clip | Motion library with bind rig and one rotation track |
| 4 | Mesh | Interleaved vertex data and indices |
| 8 | Color | Chart size and packed sRGB mip chain |
| 16 | Material | Base color binding and color fingerprint |
| 32 | Sound | Verbatim RIFF file including PCM data |
| 64 | Model | Ordered rig, clip, mesh and material fingerprints |

The graph is fixed for this profile. The sound is independently addressable. The game creates its own linear normal and ORM maps and combines them with the color sheet via `rakt.surface.bind`. A texture edit recooks color, material and model. A UV edit recooks the mesh and model. Source hashing and package fingerprinting still read input and resident bytes on every call.

## Supported input profile

The [glTF reader](../engine/import_gltf.blood) follows a constrained [Khronos glTF 2.0](https://registry.khronos.org/glTF/specs/2.0/glTF-2.0.html) profile. Use one JSON scene with the skeleton root first and a skinned mesh second, one external binary buffer, one indexed triangle primitive, one default metallic-roughness material with a base-color texture, one image and the default sampler. Supply a buffer no larger than 32 MiB and a document no larger than 1 MiB. The loader performs bounds, stride, component, index, hierarchy and referenced resource checks. It implements the following subset.

- Vertex positions, unit normals, signed tangents, UV0 and four weights use float32. Joint indices use unsigned bytes. Triangle indices use 16-bit or 32-bit unsigned integers. The cooked stream begins with little-endian UInt32 vertex and index counts. The 68-byte vertex records contain position at offset 0, normal 12, tangent 24, UV 40, joints 48 and weights 52. UInt32 indices follow. The importer retains every vertex in file order, including coincident positions on UV seams.
- Use a single ordered skin with aligned bind axes, translated joints and matching inverse binds. Joint roles start at 1 in skin order. One LINEAR quaternion channel must start at zero and use keys on a 60 Hz grid. The motion player uses normalized shortest-arc interpolation. The imported mesh preserves four influences. The sample selects its two nonzero weights for the existing two-weight CPU skinner.
- The [media reader](../engine/import_media.blood) accepts non-interlaced PNGs ([gray, gray with alpha, RGB, RGBA or a palette](models.md#png-pictures)) with 8 bits per channel, or 1, 2 or 4 bits for gray and palette, up to 16 MiB, square power-of-two sides up to 1,024 and filters 0–4. Mips use the [atlas API](mips.md) with repeat addressing. Color uses sRGB with linear alpha. Tangent and mask data use linear channels.
- RIFF WAVE supports one mono PCM16 data chunk, a 16-byte format chunk and sample rates from 8 to 192 kHz within 32 MiB. The route reads the repository's existing Ember recording without playing or altering it.

Use [rakt.gltf](models.md) for GLB, embedded resources, sparse accessors, morphs, arbitrary node transforms, custom material factors and multiple clips. This reader is a runtime loader for the described subset. It does not perform full schema validation or preserve optional features outside the profile. Reload is synchronous and owner-triggered.

## Reproduce

Run `blood run rakt.bench` on a committed revision. To run only the standalone game with Blood 0.0.19, use these commands from the repository root.

```sh
set -e
stage=$(mktemp -d)
git archive HEAD examples/consumer | tar -xf - -C "$stage"
root="$stage/examples/consumer"
git archive HEAD LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal | tar -xf - -C "$root/kit"
git show HEAD:docs/evidence/ember.wav > "$root/ember.wav"
cd "$root"
blood build yard.banner -o banner-check
./banner-check
```

Yard provides the two external resources named in the glTF document from memory. The four frames must show red, green, green and green as the hinge rotates. The final mixed vertex must reach Y = 1.5 m. The game also checks opposite tangent signs and distinct UVs at the seam, a bad joint and triangle index, a failed late WAV validation, stale handles, the last of 35 independently decoded recording pages and all 70,000 PCM frames by byte comparison.

| Operation | Change mask | Expected publication |
| --- | --- | --- |
| Initial load | 127 | All seven records |
| Replace red with green | 88 | Color, material and model |
| Missing binary reference | 0 | Same bytes, revisions and fingerprint as green |
| Restore buffer and change UV | 68 | Mesh and model |

The report's `reload_ns` array follows these operations in order. Timings include import, cooking and fingerprinting and exclude file reads, game rendering and the additional negative tests. Inspect `fixed` against `other` for Compact versus Fast. Raw byte counts must agree. Compressed page counts and fingerprints must differ.
