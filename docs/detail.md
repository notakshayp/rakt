# Mesh detail during a camera sweep

At 4.90 m a sphere spans 131.3 pixels. Approaching it keeps the medium mesh selected. Retreating from a close view keeps the fine mesh selected. Small movements across 128 pixels therefore leave the current choice stable.

Run the sweep with Blood 0.0.19 from the repository root.

```sh
mkdir -p out
blood build rakt.spatial.detail_sweep -o out/detail
./out/detail
```

The camera travels along the Z axis toward a stationary sphere of radius 0.5 m, then backs away. The lens has a 160 px focal length at 320 × 180. The view renders at 1280 × 720, so the effective focal length is 640 px. The [Blood demo](../engine/detail.blood) prints the following CSV, rounding only for display.

```csv
distance_cm,diameter_px,tier
2500,25.6,coarse
2000,32.0,coarse
1900,33.7,coarse
1750,36.6,medium
2000,32.0,medium
510,126.1,medium
490,131.3,medium
460,140.0,medium
440,146.4,fine
490,131.3,fine
510,126.1,fine
580,110.8,medium
2000,32.0,medium
2300,27.8,coarse
```

## Using the selector

Call `rakt.spatial.mesh_detail(view, center, radius_m, previous)` with a camera view, world coordinates in metres and the last selected tier for this mesh in this view. Begin with `.Hidden` and reset to it on a camera cut. Keep each instance and each camera’s history separate. The returned `Detail` contains `tier`, `diameter_px` and `near_clipped`.

| Boundary | First visible frame | Upgrade at | Downgrade below |
| --- | ---: | ---: | ---: |
| Coarse to medium | 32 px | 36 px | 28 px |
| Medium to fine | 128 px | 144 px | 112 px |

The selector uses the major axis of the projected sphere, capped at the viewport diagonal. An object partly outside the frame retains its full projected estimate. A near-plane intersection selects fine detail and reports the diagonal as a conservative upper bound. A sphere fully behind the near plane or outside a frustum plane returns hidden. This test cannot detect occlusion by other meshes.

The sweep demonstrates the selection policy in [issue #5](https://github.com/notakshayp/rakt/issues/5). [Alpine Pass](benchmarks.md#alpine-pass) exercises mesh variants. Further renderer work is tracked in [issue #3](https://github.com/notakshayp/rakt/issues/3).

## Query detail without allocating pixels

Create a projection once per view with `rakt.spatial.projection(camera,width,height)`. Supply actual output pixels. Height converts the 180-line reference lens to pixels, so ultrawide displays expand the horizontal field. Set `far_m` to an optional positive axial distance. Keep the basis orthonormal. A reflected basis is valid. Recreate the projection after rotating the camera, or provide all three axes explicitly.

For one object, call `sphere_detail(projection,center,radius_m,previous,.{})` in `rakt.spatial`. The CPU wrapper uses the same selector. For a batch, retain one `detail_history(bounds.len())` per camera and call `select_detail(mut history,projection,bounds.view_of(),.{})`. Keep slot order stable. Reset a reused slot to `.Hidden` or call `detail_cut(mut history)` when reordering or jumping cameras. A pre-sized history avoids allocations during selection.

Use `detail_asset(tier)` to map coarse, medium and fine to 0, 1 and 2 respectively. Hidden returns no index. `changed` counts all transitions and `visibility_changed` counts entries and exits. A full-detail pass only needs new indices on a visibility change. Changing the source geometry or camera mode requires a fresh submission.

[Inspect a single instance over MCP](agent.md#inspect-mesh-detail) · [Run the shared benchmarks](benchmarks.md) · [Change Metal indices](metal-consumer.md#switch-detail-while-keeping-vertices-on-the-gpu)

## Blend two meshes by size

A tier switch is a step, even when a timer dissolves it. For meshes that differ visibly, use sizes instead of history.

1. Call `detail_bands(policy, 0.2)` once. It spreads each boundary by 20% and returns none if the two ranges would meet.
2. When you rebuild a draw list, call `view_size(projection, center, radius_m)` and `detail_layers(size, bands, margin)`. List both assets when they differ. `margin` covers movement until the next rebuild.
3. Each frame, evaluate `detail_mix(size, bands)` in the shader. Show the finer mesh on that share of pixels and the coarser mesh on the rest.

`view_size` ignores where in the frame an object sits, so turning or banking cannot start a blend.

## Keep displaced ground still

[Ground rings](../engine/ground_rings.blood) are nested grids around a camera. Pass a `RingPolicy` to `ring_indices` for one unchanging triangle list, and run `ring_vertex` in the shader. Heights must be a function of world position and level of detail only. `ReliefTile` stores repeating bumps with matching mips. `ring_surface` gives the drawn height on the CPU for tests. The [standalone example](../examples/consumer/ground/main.blood) checks a flight without a GPU.

## Experimental forest flight

[Alpine Scans](alpine-scans.md) uses separate histories for terrain and props in the camera and lake reflection. It adds instancing and multiple passes in the sample. [Issue #17](https://github.com/notakshayp/rakt/issues/17) tracks the shared renderer work needed to replace those direct Metal calls.

## Submit visible triangles

Use [append_visible_indices](../engine/visible_indices.blood) after selecting detail for a view. Keep vertex data resident and store absolute little-endian UInt32 indices in a separate pool. Each object has three `IndexSpan` entries in coarse, medium, fine order. Each span holds a start byte offset and an exclusive end byte offset. Point all three at the same range for an object with one mesh.

```blood
let counts = rakt.spatial.select_detail(mut history,view,bounds.view_of(),.{})
indices.clear()
let .Ok(batch) = rakt.spatial.append_visible_indices(mut indices,pool.view_of(),
    spans.view_of(),history.tiers.view_of(),.Adaptive) else { return "invalid_spans" }
assert batch.skipped == counts.hidden
```

The output owns the copied bytes. Reuse it across frames, clearing once per view. Append more groups for other materials or detail policies that address the same vertex buffer. Keep each view’s history separate. See [Alpine Pass](../examples/consumer/alpine/detail.blood) for terrain, props and an always-visible horizon.

| Mode | Submitted geometry |
| --- | --- |
| `.Resident` | Fine meshes for every slot, including hidden ones, for comparison |
| `.Culled` | Fine meshes for visible slots only |
| `.Adaptive` | The chosen mesh for each visible slot |

The engine checks the table length and each selected span before copying. A span must start on a four-byte boundary, contain whole triangles and fit in the pool. A failed group leaves previously appended bytes intact. The renderer still validates vertex references at upload. Skip the draw entirely when the final output is empty, since the Metal upload requires nonempty data. Never reuse the previous draw for an empty view.

Run `blood run rakt.measure_visibility` to inspect both directions in a fixed field. The front and back views have different visible sets. A ridge inside the frame can still hide submitted objects. [Occlusion culling](https://github.com/notakshayp/rakt/issues/21) tracks that separate optimization.
