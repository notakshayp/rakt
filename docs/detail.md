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

There are three entry points over one implementation.

| Call | Needs | Use |
| --- | --- | --- |
| `mesh_detail(view, center, radius_m, previous)` | A rendered `View` | CPU scenes that already own a canvas |
| `sphere_detail(projection, center, radius_m, previous, policy)` | No framebuffer | One object |
| `select_detail(mut history, projection, bounds, policy)` | No framebuffer | Every object in one camera, every update |

A [`Projection`](../engine/projection.blood) holds the camera, basis, projection shifts, output width and height, and an optional far distance. Build one with `projection(camera, width, height)` or from a view with `view_projection(view)`. `project_sphere` answers visibility, axial depth, diameter and near clipping without a tier.

`focal_px` keeps its meaning on the 320 × 180 reference image. Height alone sets the pixel scale, so 540, 720 and 1080 lines give 3, 4 and 6, and 768 gives 4.267. Extra width shows more at the sides and leaves sizes unchanged. The Prism shader always maps 160 reference pixels to the half width, so it stretches a target that is not 16:9. Divide by `90*width/height` in your shader to match an ultrawide `Projection`.

| Boundary (default policy) | First visible frame | Upgrade at | Downgrade below |
| --- | ---: | ---: | ---: |
| Coarse to medium | 32 px | 36 px | 28 px |
| Medium to fine | 128 px | 144 px | 112 px |

`DetailPolicy` changes the two first-frame boundaries. The margin stays at 12.5%. Use separate policies and histories for groups of different size, such as hillsides and trees.

The selector uses the major axis of the projected sphere, capped at the viewport diagonal. An object partly outside the frame retains its full projected estimate. A near-plane intersection selects fine detail and reports the diagonal as a conservative upper bound. A sphere fully behind the near plane, beyond the far distance or outside a side plane returns hidden. Non-finite or impossible cameras, targets, radii and policies also return hidden. This test cannot detect occlusion by other meshes.

## History and asset indices

`detail_history(count)` allocates one tier per object. `tiers[i]` belongs to `bounds[i]`, so an object keeps its index for as long as it exists. Give a removed object a zero radius to hold its slot. Keep one history per camera and per bounds list. A mirror, shadow or split-screen camera needs its own. Call `detail_cut` after a camera cut. It forgets the tiers and keeps the storage.

`detail_asset(tier)` maps coarse, medium and fine to 0, 1 and 2, and hidden to `.None`. Store each model's variants in that order and draw entry `model*3 + asset`.

`select_detail` returns `DetailCounts`, which derives JSON for tools and logs. `hidden + coarse + medium + fine` always equals `total`. `changed` includes objects that entered or left the view.

The forest view in Alpine Scans reported this for its props.

```json
{"total":63516,"hidden":23726,"coarse":38183,"medium":1477,"fine":130,"near_clipped":10,"changed":39790}
```

## Cost over 10,000 spheres

```sh
blood build rakt.measure_detail -o out/detail-bench
./out/detail-bench
blood profile --alloc --runs 1 --warmup 0 rakt.measure_detail
```

The [benchmark](../qa_detail.blood) flies a camera through 10,000 fixed spheres at 1920 × 1080. It makes 300 warm calls and times 1,200 more. Three runs on an Apple M5 gave these results.

| Measured | Result |
| --- | ---: |
| One batch of 10,000, median | 0.057–0.064 ms |
| One batch of 10,000, p95 | 0.078–0.092 ms |
| Heap allocations in all 1,500 selections | 0 |
| Heap allocations to create the history | 1 |

Times are wall clock and include system load. Allocations come from the runtime counter around each call. From the source, a later call can allocate only when the bounds list outgrows the history. A test runs selection under a zero-allocation budget. Tier totals are deterministic and matched in all three runs.

[Alpine Pass](../examples/consumer/alpine/main.blood) switches index ranges with this API. The experimental [Alpine Scans](alpine-scans.md) adds instancing and a mirrored view. The sweep above demonstrates the policy from [issue #5](https://github.com/notakshayp/rakt/issues/5). The wider work is tracked in [issue #15](https://github.com/notakshayp/rakt/issues/15).
