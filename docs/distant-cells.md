# Travel and restore distant cells

[Public cell API](../engine/cells.blood) · [Prism route](../examples/consumer/prism/distant.blood) · [Shared benchmark](../bench/distant.blood) · [Save slots](saves.md)

## Reproduce

Use Blood 0.0.19. Run `blood run rakt.bench` from a committed checkout or export the independent package below to a fresh directory. The two commands run in different processes. The writer refuses to replace an existing save folder.

```sh
set -e
stage=$(mktemp -d)
git archive HEAD examples/consumer | tar -xf - -C "$stage"
root="$stage/examples/consumer"
git archive HEAD LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal | tar -xf - -C "$root/kit"
cd "$root"
blood check
blood build prism.distant_write -o valley-writer
blood build prism.distant_read -o valley-reader
./valley-writer
./valley-reader
```

Each command prints a JSON line. Compare both `trip` objects. They must match exactly, including a digest over every generated position, identity and property in visit order and another over the save state. The suite checks the two processes against one another.

Prism visits 4,096 distinct cells from (0, 0) to (900,000,000, −700,000,000), returns to the start and visits the summit again. The summit offset is 230.4 billion metres east and 179.2 billion metres south. Each visit regenerates eight entities and releases them before advancing. The two revisits also compare complete cell serializations within each process. Visiting clean cells leaves the snapshot bytes unchanged after returning to the same position.

## World contract

- Each cell spans 256 metres. X and Z indices range from −1,073,741,824 through 1,073,741,823. Bias both axes by 2³⁰, then place X in the upper 31 bits and Z in the lower 31 bits of a 62-bit key. No wrapping or hashing is involved in identity.
- A `Position` holds canonical integer micrometres in [0, 256,000,000) on X and Z. Altitude Y is within ±1,000,000,000,000 micrometres. Use `offset` for a movement of up to one cell per axis or construct a validated position for a longer jump. `relative` subtracts integers before converting to metres. Draw local positions with a zero camera eye. Cull remote geometry before packing it.
- A world seed is an unsigned 62-bit integer. A generator version is in 1–4,294,967,295 and density is 1–1,024 entities per cell. Stable references use the cell key, one-based ordinal and generator version. A change to the spawn rules or ordinals requires a version bump. The game supplies a deterministic callback using the ordinal and engine-provided random value.
- Call `initial` to create a schema 1 `cells-v1` snapshot. Keep the active cell, optional transition, references and game fields in the save. Applications needing subcell resume can persist canonical offsets as game fields. Integer JSON values must be read without conversion through floating point.
- Call `assign` to change one authored value, harvest flag or simulated value. The one-based change key is three times the zero-based entity ordinal plus 1, 2 or 3 respectively. Repeated assignments coalesce. The game decides when to edit and how to advance simulation. The engine regenerates a requested cell on demand and applies only its recorded changes.
- Use `rakt.saves.stage` and `publish` under the [save contract](saves.md). A slot permits 4,096 changed properties, 1,024 references, 128 fields and 1 MiB per encoded generation. Loading validates fingerprints, ordinals, channels, references and unique property keys before changing live state. `rakt.cells.restore` rejects incompatible seeds, generator versions and densities. No automatic generator migration is attempted.

## What the check measures

The writer publishes a baseline, then changes a post, harvests a tree, advances a clock twice and edits a rock. Four rows remain. Both runs must report `[-73,1,721,1050]`. The reader rejects a newer generator without changing live state before restoring generation two. `before`, `bytes` and `growth` measure the baseline, edited generation and difference. `disk` sums the lengths of both committed files. `peak_rss_bytes` measures each entire process, including runtime and rendering allocations. Build first and start each executable directly to exclude the compiler's high-water mark. The incremental digest uses bounded memory. The journal scan is linear in the number of recorded properties.

For 33 poses, a camera crosses a cell boundary in 5 mm steps. The game submits the same pennant near the origin and at the summit to the CPU triangle rasterizer with camera-relative vertices rounded to float32. All 1,900,800 pairs of color, object ID and depth values must agree. The visible centroid must move eight pixels. With a 200-pixel focal length and a four-metre depth, each step should move the projected tip by 0.25 pixels. Jitter is the largest absolute deviation from this motion in millionths of a pixel. The control converts absolute X positions to float32 before subtraction and loses the movement. This is a CPU projection and raster test. It does not measure presentation or hardware frame pacing.
