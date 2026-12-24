# Reduce a static mesh offline

[`rakt.spatial.reduce_indexed`](../engine/reduction.blood) removes interior vertices from one indexed triangle mesh until a distance budget is spent. [Render the transition](#render-the-transition) to compare coverage, shadows and motion against the original mesh.

## Reproduce

From the repository root, export the consumer workspace with Blood 0.0.19.

```sh
set -e
stage=$(mktemp -d)
git archive HEAD examples/consumer | tar -xf - -C "$stage"
root="$stage/examples/consumer"
git archive HEAD LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal | tar -xf - -C "$root/kit"
cd "$root"
blood test
blood run prism.reduction
blood run prism.reduction_route
blood run prism.reduction_walk
```

The [Prism fixture](../examples/consumer/prism/reduction.blood) prints one JSON object and exits 0. Its test pins the whole object. Any failed check prints `{"ok":false}` and exits 1.

| Case | Budget | Bound | Sampled | Triangles | Indices only | Stored alone |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Seamed sheet, source | | | | 1,152 | 13,824 B | 24,224 B |
| Tier 1 | 2 mm | 1.989 mm | 1.884 mm | 696 | 8,352 B | 15,104 B |
| Tier 2 | 8 mm | 7.998 mm | 3.632 mm | 314 | 3,768 B | 7,464 B |
| Tier 3 | 30 mm | 29.269 mm | 11.118 mm | 184 | 2,208 B | 4,864 B |
| Hard ridge, source | | | | 512 | 6,144 B | 10,768 B |
| All three tiers | 2, 8, 30 mm | 0 | 0 | 98 | 1,176 B | 2,488 B |

The sheet is a 2 m curved surface with two materials. Its 144 perimeter and seam edges survive in every tier. The roof is two flat slopes that share a ridge. Its 64 border and 16 ridge edges survive. For each triangle the fixture samples the first corner, first edge midpoint and centroid against every triangle of the other surface. It checks both directions. These samples can miss the true maximum.

## Use it

```blood
let budgets:Vec<f64> = [0.002,0.008,0.03]
let .Ok(r) = rakt.spatial.reduce_indexed(mesh,budgets.view_of(),.{}) else { return }
let alone = rakt.spatial.compact_indexed(mesh.vertices,r.tiers[1].indices)
```

1. Pass a `rakt.spatial.Indexed` mesh with 16-byte vertices, and 1 to 16 strictly ascending budgets in metres. Weld it first with `rakt.spatial.indexed`. Unwelded triangles are all borders, so nothing can move.
2. Each tier reports its budget, bound, triangle and vertex counts and byte costs. Its indices address the source vertex table. To switch tiers with one resident vertex buffer, pass them to `rakt.mac.upload_indices`.
3. Use `compact_indexed` to store one tier without the vertices it dropped. `compact_bytes` is that size.
4. Failures return `invalid_policy`, `invalid_budgets`, `invalid_mesh`, `mesh_too_large` or `degenerate_triangle`.

| Policy field | Default | Meaning |
| --- | ---: | --- |
| `hard_cos` | 0.7 | Lock an edge whose face normals differ by more than about 46° |
| `normal_cos` | 0.7 | Keep each triangle within about 46° of the source triangle it came from |
| `min_shape` | 0.05 | Smallest twice-area over longest side squared for a changed triangle |

## What stays fixed

A vertex is locked if it touches an open or irregular edge, shares its position with another used vertex, meets a hard edge, or touches triangles with a different surface word. Locked vertices never move or disappear. Other vertices collapse onto an existing neighbour, so no new positions or attributes are created. A collapse is refused if it would pinch the surface, stack two triangles, fold the patch or break a policy limit.

## What the bound means

Before and after a collapse, the patch is a height graph over the same polygon. The height difference is largest at the removed vertex or where an old edge crosses a new one, so checking those points gives the largest gap for that step. The gap is added to the largest error already carried by the patch. The result limits the distance between the source and tier in both directions. It is conservative and usually larger than the real distance.

## Select tiers by screen error

Pass the source and all tiers' enclosing sphere, a projection and a positive pixel limit to [reduction_mix](../engine/reduction_view.blood). Slot zero is the source. Slot 1 uses `mesh.tiers[0].indices`. When the two returned slots differ, use complementary coverage for the two draws, with `coarse_share` assigned to the coarser tier. Use a consistent sample for each pair and reuse the decision where different passes need to agree. A near-plane crossing or an invalid lens returns the source.

The selector scales the distance bound by focal length in output pixels divided by the sphere's nearest depth. An extra factor accounts for off-axis movement in depth. The fade begins when the estimate falls below the limit and ends at 75% of the limit. If two ranges would overlap, the coarser transition moves farther away. This limits the number of simultaneous tiers to two.

The [selection test](../examples/consumer/prism/reduction_route.blood) sweeps a 1.5 m sphere out to 34 m, cuts to the closest pose and checks the reverse journey. A 1280 × 720 lens and a one-pixel limit yield 36 blended poses. All 181 pairs must repeat exactly and all three boundaries must blend. The benchmark measures one sheet bake and the whole sweep, including comparisons, in nanoseconds.

## Render the transition

![Full and adaptive geometry above the corresponding light silhouettes](evidence/reduction-walk.png)

Full geometry is on the left and adaptive geometry on the right. The bottom row shows the light’s view. The [83-frame sequence](evidence/reduction-walk.png) plays at 12 frames per second for inspection. Its RGB frames match the Metal captures byte for byte.

The separate [Prism game](../examples/consumer/prism/reduction_walk.blood) bakes two firs, a cliff and thin metal railings into one object. One source mesh supplies all three views of the geometry. The 16-sided crowns can simplify while the ten-sided posts keep their edges. With the default hard-edge threshold, the first CPU run lost 232 railing samples beyond one pixel of corresponding coverage. This game sets `hard_cos` to 0.84, which protects the posts’ 36° corners. A distance limit alone cannot preserve subpixel objects.

| Tier | Bound | Stored alone | Triangles |
| --- | ---: | ---: | ---: |
| Source | 0 | 47,376 B | 2,176 |
| 18 mm | 17.936 mm | 33,656 B | 1,490 |
| 55 mm | 53.655 mm | 30,656 B | 1,340 |

The resident table needs 81,336 B. It shares 1,329 source vertices across all three index ranges. The smaller standalone sizes assume compaction and separate ownership.

1. Build a [`reduction_table`](../engine/reduction_draw.blood) with the original `Indexed` geometry and its `Reduction`. The returned `mesh` stores one vertex buffer and all tiers’ indices, starting with the source. Upload that mesh once through `rakt.mac.upload_mesh`. Reserve it for reduction draws. A regular indexed draw would submit every tier at once.
2. Each frame call `reduction_mix` with the current projection and enclosing sphere, then `reduction_draw(table,mix)`. Reuse that draw for the light and camera. For different scales, calculate both estimates and use the more detailed selection. The fixture uses matched lenses, object distances and resolutions. The two projections view the object from different directions.
3. Pass the draw to `rakt.mac.present_reduction` for live presentation or `capture_reduction` for a top-down BGRA8 diagnostic. Both use [the indexed Metal path](../platform/device.blood) and a `ReductionView`. Set `previous` to the prior camera, or `.None` at a cut, seek or resize. For a portable reference call `reduction_reference` with the same draw and camera. It resolves one isolated object into a CPU `View`.
4. [The Metal shader](../engine/reduction.metal) reads the usual vertices at slot 0 and two camera records plus the output size at slot 1. It tests complementary 8 × 8 ordered coverage before depth writes. A zero or full share costs one draw. A mixed share submits both tiers in one pass with shared depth. Use the material’s high byte as a nonzero surface ID. Keep that ID constant across a triangle.

The shader uses pass 0 for shaded geometry, 1 for ID and motion, and 2 for ID and shadow-map depth. Pass 1 encodes motion as current minus previous position in top-left output pixels, in eighths of a pixel centered at 128. Zero in both channels means invalid history. The diagnostic channels saturate near ±16 px. The underlying velocity calculation has no such limit. Pass 2 packs axial depth in millimetres, capped at 65,535 mm. A game can keep the projection and `lodKeep` functions and replace the fragment output with its own material.

### Matched route

`blood run prism.reduction_walk` compares CPU rasters for a 320 × 180 retreat from 4.6 m to 22.6 m, the reverse journey and a final cut to the far pose. The first frame and the cut both clear history. The pixel limit is 0.85. Frames 13–15 submit 3,666 triangles and frames 30–35 submit 2,830, with the same counts on return. The two ranges use the same vertex positions and identities for every projection. Motion reprojects the winning point into the previous lens, independent of previous triangle numbering.

The fixture rejects an ID mismatch without support in the other view’s 3 × 3 neighbourhood, a mismatch rate of 1% or more, or missing object classes. Both camera silhouettes and shadow depth must repeat on return, including the cut. The mean absolute depth difference summed over matching light IDs and divided by the source's lit pixel count must stay below 5 mm. Fewer than one component in 10,000 may deviate by more than 0.25 px from source motion.

In the [CPU run](evidence/reduction-cpu.json), 87 of 297,548 camera pixels and 26 of 291,518 light pixels changed ID. Every change stayed at an edge. All 84 repeat checks passed, with a maximum motion difference of 0.125 px. The JSON includes projected bounds in thousandths of a pixel, triangle counts and coarse samples by frame. These measurements cover static geometry and moving views. Light checks compare the shadow map itself, before receiver filtering.

The [Metal run](evidence/reduction-metal.json) changed 89 of 297,538 camera samples and 30 of 291,538 light samples. Every difference stayed at an edge. The maximum motion difference was 0.125 px across 567,546 measured components. The largest projected error bound was 0.822 px. Every one of the 2,073,600 mixed samples agreed with the pixel selected from the separate fine and coarse renders.

| Camera draw, macOS 27.2.1 arm64, Blood 0.0.19 | Poses | GPU p50 | GPU p95 |
| --- | ---: | ---: | ---: |
| Source | 83 | 335 µs | 2,017 µs |
| Adaptive | 83 | 252 µs | 2,210 µs |
| Fine alone during a fade | 18 | 124 µs | 1,436 µs |
| Coarse alone during a fade | 18 | 230 µs | 2,531 µs |
| Both tiers during a fade | 18 | 240 µs | 2,844 µs |

Times use nearest ranks from [the measured revision](https://github.com/notakshayp/rakt/commit/80a6479991c9f43cd4816b3b1b06582893f96de3). The 18-frame p95 is the slowest sample. The two-draw median was 116 µs above the fine-only median. The spread is too wide to infer a speedup or predict live frame rates.

### Run the Metal comparison

Run `blood run rakt.bench -- --metal` at the repository root, or continue from the exported consumer workspace above with these commands.

```sh
mkdir -p MeshCheck.app/Contents/MacOS MeshCheck.app/Contents/Resources
cp prism/Info.plist MeshCheck.app/Contents/
cp kit/engine/reduction.metal MeshCheck.app/Contents/Resources/
echo yes > MeshCheck.app/Contents/Resources/lod-check.txt
blood build prism.main -o MeshCheck.app/Contents/MacOS/prism
codesign --force --sign - MeshCheck.app
codesign --verify --strict MeshCheck.app
open -n -W MeshCheck.app
cat prism-results/lod.json
```

The [Metal test](../examples/consumer/prism/reduction_gpu.blood) warms six frames and alternates source and adaptive submission order. At each of the 18 mixed frames it draws fine and coarse separately and verifies the selected pixel against those two independent captures for both camera and light. That checks 2,073,600 samples, including background. GPU command times in µs exclude readback, image encoding and CPU setup. They measure offscreen draws at this scale. For the full suite, find the 83 matched frames under `mesh/` in the run directory. The standalone command writes `prism-results/lod-0.png` through `lod-82.png`.

## Limits

- The calculation uses `f64` without interval arithmetic. The bound excludes rounding, which is tiny beside ordinary budgets. Do not treat it as a formal proof.
- A projected distance estimate cannot predict shading, texture stretch or the visibility of a thin feature.
- Locked borders and seams also keep their straight, redundant vertices. A mesh made mostly of seams barely shrinks.
- Per-vertex color or UV gradients in the surface word lock those vertices. There is no attribute error metric.
- Distant parts of a surface can still touch or cross each other. Only local folds are checked.
- The limit is 20,000 triangles and 60,000 vertices. A vertex with more than 64 triangles is locked. Reduction runs offline on the CPU.
- The baker handles one static mesh. Deformation, streaming and object merging are outside this API.
