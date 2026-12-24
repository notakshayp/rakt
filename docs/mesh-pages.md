# Mesh pages

The [Prism quarry](../examples/consumer/prism/quarry.blood) uses two placements of the complete [Boulder 01 scan](../examples/consumer/alpine_scans/BOULDER.md), each with 66,122 triangles. The route moves from a valley overlook toward the west stone, jumps to its eastern twin and returns. The game supplies placement, lighting, camera and quality targets. The test runs offline.

| View | Fully resident | Paged |
| --- | --- | --- |
| Valley, frame 0 | ![Distant stones below the ridge](evidence/quarry-resident-0.png) | ![Root clusters from the overlook](evidence/quarry-paged-0.png) |
| Approach, frame 40 | ![Both scanned rocks during descent](evidence/quarry-resident-40.png) | ![Mixed root and child pages on approach](evidence/quarry-paged-40.png) |
| Jump east, frame 64 | ![Full fine surface after the east jump](evidence/quarry-resident-64.png) | ![Coarser facets with page delivery withheld](evidence/quarry-paged-64.png) |
| Same east pose, frame 95 | ![Fine reference at frame 95](evidence/quarry-resident-95.png) | ![All east pages delivered](evidence/quarry-paged-95.png) |

Look at the facets on the central ridge of the rock. They are visibly coarser immediately after the jump. The camera holds still while the pages load. Both the PNG and rock depth buffer match exactly by frame 95.

## Build once

Use [`rakt.pages.append`](../engine/cluster_build.blood) to add a world-space `rakt.spatial.Indexed` mesh with a nonzero unique asset ID to an `Archive`. Each vertex is three float32 coordinates and one surface word, each index a little-endian u32. The example removes the source UVs and welds identical positions with the same surface word. Keep separate vertices where attributes must stay distinct.

The last two arguments control the spatial bins per axis. Prism partitions triangles by their centroids into a 4 × 4 × 4 grid. Every occupied cell gets a covering root plus one original-resolution child page per occupied octant. The root bins interior vertices by surface and position on a 26 × 26 × 26 grid. Vertices shared across clusters, open boundaries and non-manifold edges keep their positions. The builder compares the directed edges of the simplified cluster against its original faces. Opposite edges cancel. A changed boundary or empty result retains all original faces.

Persist `std.json.encode(archive.catalog)` plus each `archive.data[id]` separately. A page contains its local vertex buffer followed by its index buffer. The catalog records counts, CRC32, original bounds, child ranges and the largest vertex displacement in metres. CRC32 catches accidental corruption. Use a trusted catalog and authenticate externally supplied content separately.

## Run a camera

1. Decode the version 1 catalog and call [`rakt.pages.open_cache(move catalog,limit,false)`](../engine/cluster_cache.blood). The byte limit covers resident vertex and index data together. The function refuses a limit smaller than the sum of all roots. The resident comparison passes `true` and loads every leaf instead.
2. Read each page returned by `bootstrap(cache)` and call `supply(mut cache,ticket,bytes)`. Until bootstrap completes, planning returns `page_cold`.
3. Call `plan(mut cache,lens,threshold_px,max_requests,max_bytes)` once per view. It culls whole clusters with the [chunk frustum](visibility.md#resident-chunks). The projected error estimate multiplies displacement by focal pixels and divides by the nearest axial distance of the bounds, clamped at the near plane. The highest estimates above threshold get space first. The selector reserves entire sibling sets, evicts unselected detail and returns a bounded list of missing pages. Set the byte cap high enough for the largest child to make progress.
4. Supply any available responses for this plan, then call `select(cache)`. A missing child keeps the whole parent visible, including after a cut or an eviction. A new plan expires old tickets. Discard a late response or resubmit cached bytes with a current matching ticket. A bad checksum or mismatched ticket cannot replace the cover.
5. Draw `cache.buffers[id].mesh` for each ID in `cut.pages` before the next plan. Treat buffers as read-only. Each upload validates and commits a [resident chunk](../engine/chunks.blood). Retirement invalidates its handle. `stats(cache)` reports live handles and byte totals. `asset_stats(cache,id)` reports requests, drops, roots, pages, current bytes and peak bytes per asset.

## Reproduce

Use Blood 0.0.19 and run `blood run rakt.bench` from the checkout. The **Mesh pages** record in `out/benchmarks/report.json` includes scan inspection, packing, resident, paged and comparison reports. The revision directory contains paired PNGs. To inspect intermediate files in a separate workspace run the following from a clean checkout.

```sh
set -e
stage=$(mktemp -d)
git archive HEAD examples/consumer | tar -xf - -C "$stage"
game="$stage/examples/consumer"
git archive HEAD LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal | tar -xf - -C "$game/kit"
cd "$game"
blood build prism.quarry -o quarry-run
./quarry-run inspect
./quarry-run pack
./quarry-run resident
./quarry-run paged
./quarry-run compare
```

The [flight](../examples/consumer/prism/quarry_flight.blood) renders the same 128 poses at 320 × 180 in separate fresh processes. The paged run uses a 2,100,000-byte limit, 1.1 pixel threshold, 12 reads and 98,304 bytes per frame. It withholds every response on frames 64–66 and 96–98. Each of those frames must draw a covering mesh. Both assets must suffer actual eviction. The reference keeps all original faces loaded and uses the same cluster visibility test.

The [comparison](../examples/consumer/prism/quarry_compare.blood) reads reciprocal depth from both runs. It checks every pixel in every frame. Coverage reports both missing and excess silhouette samples. The maximum screen error is the largest city-block distance to the opposite mask in either direction. Enclosed holes count reference-covered pixels missing in the candidate and disconnected from background at the viewport border. Moving contours and openings reaching a viewport edge are included in the silhouette measurements. Mean absolute depth error covers overlapping rock pixels. The two settled frames after the jumps must match all reference rock depths byte for byte.

The frame timer includes allocation, planning, synchronous page reads, staging, validation, chunk commits and CPU triangle rasterization. Image and depth writes are outside that timer. The p95 uses nearest rank. A stall is a frame with at least 1 ms of synchronous page work. Process high-water RSS includes runtime, catalog, staging and image buffers. The logical geometry cap excludes those, archive files and OS caches. These timings describe the CPU renderer on one run. GPU transfers, display pacing, asynchronous I/O and occlusion are unmeasured.

## Linux measurements

[Portable run at `a54acd34c1a1`](https://github.com/notakshayp/rakt/actions/runs/51520942179/job/159224367408) · Blood 0.0.19 · Linux x86-64 · [JSON measurements](evidence/quarry.json). Each mode ran once, resident first. Timing includes the two jumps and the waiting frames.

| Metric | Resident | Paged |
| --- | ---: | ---: |
| Peak resident geometry, bytes | 2,879,248 | 2,067,560 |
| Peak process RSS, bytes | 7,290,880 | 6,762,496 |
| Initial page load, ms | 7.656 | 1.747 |
| Bytes uploaded during motion | 0 | 5,251,184 |
| CPU upload time during motion, ms | 0 | 10.180 |
| Longest synchronous batch, ms | 0 | 0.198 |
| Batches taking at least 1 ms | 0 | 0 |
| Frame p95, ms | 17.918 | 12.885 |
| Rock triangles submitted | 11,337,637 | 5,952,261 |

The catalog has 112 root clusters covering both scans with 26,664 triangles and 627,936 bytes. The 540 child pages hold all 132,244 original triangles. Both runs culled 4,737 cluster visits. The paged route kept the parent for 2,182 visits while waiting on children. Budget pressure prevented another 1,128 refinements. The west and east stones retired 270 and 406 child pages respectively. A frame requested at most 12 pages and 98,228 bytes.

Across 2,302,786 overlapping rock pixels the mean absolute depth difference was 2.456 mm. The center hit after each jump was 715 mm away. The paged silhouette lost 5,748 samples and added 1,701 over the entire route, with zero enclosed holes. Worst contour distance was 5 pixels, the regression limit for this fixture. The 1.1 pixel selector threshold requests refinement. It cannot guarantee the displayed error while geometry is absent or the byte cap prevents promotion. Motion between levels can pop.
