# World streaming

For authored placement pages, story links, layer changes and persistent edits, see [Placed worlds](cell-worlds.md).

Use [rakt.streaming](../engine/streaming.blood) for a finite grid of square cells. The game supplies assets, floor heights, source positions and worker code. The engine owns request priority, staging, proxy selection, handle lifetime and publication. [Yard](../examples/consumer/yard/stream.blood) is a complete standalone game package consumer.

## Owner loop

1. Call `world(columns,rows,edge,budget)` with positive dimensions and metres per edge. The grid starts at X = Z = 0, accepts up to 65,536 cells and uses half-open boundaries. Add cells in row-major order with `add`. Each cell has a game asset key, fixed detail byte count, collision height and permanently resident indexed proxy. The floor covers the full cell. `ground(w,x,z)` returns the exact registered height even during worker failure or a jump. Games with bridges or caves need a richer collision representation.
2. Obtain a single `ports(w)` pair. In a native [worker pool](jobs.md), loop over `rakt.jobs.receive`. Prepare the mesh named by `request.key`. Call `rakt.streaming.finish` with the indexed mesh or `rakt.jobs.finish(p,move work,false,0)` on failure. Reply once even after cancellation. Workers have no access to the world. A failed asset or invalid layout rotates its destination generation and remains eligible for retry.
3. Call `advance(mut w,p,tick,sources,jump)` with a positive increasing tick. Up to eight sources request a centre, square neighbourhood of radius 0–8 and one predicted cell at position plus velocity times lead. Selection prioritizes centres, then neighbours, then predictions. Ties use row-major order. Only the first two classes activate full detail. Predictions stay resident for fast promotion. Passing no sources starts eviction. An invalid source or repeated tick rejects the update.
4. On teleport set `jump` before polling. This invalidates the old queue generation. A returning stale payload is released before it can publish. During normal play `advance` polls without blocking and starts a batch only when the tick began idle. Draw with proxies until completion. Use `collect(mut w,p,false)` for another poll or `true` to wait explicitly at a replay boundary. The latter can stall if a worker stalls. Every batch admits at most one job per worker.
5. Use `draws(w,view)` for each camera, reflection and shadow view. It uses the resident [chunk store](../engine/chunks.blood) and each pass's own frustum. Exactly one representation of each cell is eligible. Borrow `vertices` and `indices` by handle for the current frame. Retired handles return empty buffers. For a synchronous control, `preload` installs detail before the first update.
6. Call `shutdown(mut w,p)` while the workers can still reply. It revokes requests, drains pending staging and retires every detail and proxy. Then stop, join and close the ports. Check the final counters before dropping the world.

## Budgets and diagnostics

`stats(w)` reports current and peak detail residency, active cells, transitions, prefetches, denials, failed and recovered cells, revoked and discarded jobs, and the nested chunk and worker counters. A denied lower-priority request continues to use its proxy. A deactivated cell uses its proxy immediately even when physical retirement spans multiple ticks.

- `resident` caps detail handles. `geometry_bytes` includes all permanent proxies and resident detail vertex and index bytes. The engine reserves room for the largest individual detail mesh at registration. `upload_bytes` limits aggregate detail admission and publication per streaming tick. Startup and teardown are separate.
- `workers` bounds tickets and native lanes from 1 to 64. `staging_bytes` bounds queued payloads including late replies. `retire` bounds detail retirements per tick. These are work and byte limits. Time spent by application workers is application dependent.
- The portable path stores the actual packed meshes and validates their layout. Geometry and upload totals measure logical device payloads. CPU copies, worker scratch, the collision table, allocator overhead and application memory contribute to process peak RSS. The portable route does not measure device allocations or GPU time.

## Reproduce

Run `blood run rakt.bench` on a committed revision or stage the standalone Yard package on a host with at least four native pool threads. Use Blood 0.0.19.

```sh
set -e
stage=$(mktemp -d)
git archive HEAD examples/consumer | tar -xf - -C "$stage"
root="$stage/examples/consumer"
git archive HEAD LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal | tar -xf - -C "$root/kit"
cd "$root"
blood build yard.stream_world -o stream-world
blood build yard.resident_world -o resident-world
BLOOD_THREADS=4 ./stream-world
BLOOD_THREADS=4 ./resident-world
BLOOD_THREADS=2 ./stream-world
```

The streamed run needs two runnable tokens and four carrier slots, including the waiting coordinator. Each CPU ceiling uses three real worker tasks. The resident control runs without a worker pool requirement. All fresh processes traverse 192 eight-metre cells. They walk for 48 frames, fly two cells per frame for 48 frames, reverse for 32 frames and teleport with a pending batch before walking another 64 frames. A second moving source requests detail independently. Each cell groups sixteen terrace panels into a single proxy quad. Asset 4 fails once and asset 5 returns an out-of-range index once. Both must recover.

Both routes must report 3,456 exact floor probes and zero mismatches across 11,059,200 rendered object-ID pixels. A geometric oracle checks the expected projected terrace at each pixel centre, including empty background. The streamed run permits eight detail cells, 28,160 resident geometry bytes, 4,224 upload and staging bytes per batch, three workers and three retirements per tick. The all-resident control keeps the same proxies plus all 192 detail meshes for 287,232 geometry bytes. Both must end with all handles retired and all staging bytes released.

`cold_ns` measures world construction through asset bootstrap. Frame timings include source updates, collision probes, CPU rasterization and explicit waits, excluding the pixel oracle. The last pre-jump batch stays outstanding to exercise cancellation. `p95_ns` and `p99_ns` use nearest rank over all 192 frames. `over_60hz` counts frames longer than 1/60 second. Compare times on the same machine and inspect absolute misses before interpreting small differences.
