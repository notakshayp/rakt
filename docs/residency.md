# Stream assets from disk

[Residency](../engine/residency.blood) · [Reading](../engine/residency_io.blood) · [Example flight](../examples/consumer/prism/voyage.blood) · [Check](../bench/voyage.blood)

`rakt.residency` keeps the right detail of every asset in memory. Meshes, textures, animation clips and sounds share one budget, and files are read in the background so the game never waits for them.

For travel-ordered files, deadlines and a bounded queue with cancellation, see [Reading a route from disk](travel-loading.md). Use the matching reader for each format. The original `pack` format always stores zlib data.

## Set it up

1. Give each `Asset` a position, radius and `Level`s from coarse to fine. `error_m` says how far a level strays from the finest one. Compress a level with `pack` and store its offset, size and checksum.
2. Set `Limits`. `gpu_bytes` caps meshes and textures. `cpu_bytes` caps everything else, and `staging_bytes` is the part of it for data on its way to the GPU.
3. `open` refuses a catalog with a level that could never fit.

## Each tick

```blood
let _ = rakt.residency.collect(mut store,desk)
let reads = rakt.residency.update(mut store,tick,viewers.view_of()) ?? return .None
if !rakt.residency.post(store,desk,reads.view_of()) { return .None }
for u in rakt.residency.uploads(mut store) { copy_to_gpu(u) }
```

Start a few workers. Each one loops over `take`, `fetch` and `give`. A cancelled read stops at its next 64 KB piece. Draw the level that `best` returns, and use `payload` for clips and sounds.

If the game owns persistent lists, `update_into` takes an extra `mut Vec<Errand>` argument and `uploads_into` takes a `mut Vec<Upload>`. Each returns a boolean and requires an empty destination. Consume the list before calling `truncate(0)` on it. A nonempty list is refused before the store advances or publishes anything. This protects unsubmitted requests and payloads awaiting a transfer. The [railway game](../examples/consumer/passage/load.blood) reserves sixteen entries per list and moves each accepted payload into its atlas. Other workloads may need extra capacity for uploads held across several ticks or for eviction events.

- **Choice.** A level is fine enough when its error is below `error_px` on screen. `Viewer.velocity` and `lead_s` prepare for where the viewer will be.
- **Order.** Small fallback levels load before detail, then by size on screen and `weight`.
- **Pressure.** Unseen assets leave first, then the least important detail. Nothing leaves unless that makes enough room. If the wanted level does not fit, the next one down is tried.
- **Failure.** A failed or damaged read keeps the level already shown and tries again after a doubling wait. After `tries` it gives up until you call `retry`.
- **Answers.** `reason` says why an asset looks as it does, such as `Reading`, `NoRoom` or `Broken`. `events` lists evictions, failures and full budgets.

## When a copy can fail

Use `transfers_into` with an empty reusable list of `Transfer` values.
For each ticket, borrow the verified bytes with `staging`, write the
whole level to its destination, and call `uploaded` only on success.
Keep the destination alive for the lifetime of the level. A refused
copy leaves the staging bytes charged and the previous level visible.
Clear the list and request new tickets after the next `update_into`.
A stale or repeated acknowledgement fails. A teleport or downgrade
releases held levels the game no longer wants.

Both upload interfaces share the same per-tick budget, even across
repeated calls. One larger level may go alone. The immediate `uploads`
interface is appropriate when taking ownership already completes the
transfer. See [the mapped Vulkan copy](../examples/consumer/vulkan/pages.blood)
and [the streamed game](travel-loading.md#following-a-level-into-the-game).

## Check it

The **Disk streaming** row in the [shared suite](benchmarks.md) flies past 26.8 MB of assets at 180 m/s, jumps far ahead and flies back. Every 13th read takes 40 ms longer, every 17th fails and one asset is damaged. The run records the first retry wait for asset 37's damaged level and fails if that level is ever uploaded or displayed. At tick 200 the model and blocking reader must be waiting to retry. The worker may be reading again if an earlier retry wait was observed. The report keeps the actual state at tick 200. If the game returns a failure row, the suite preserves it in the JSON report and names the rejected checkpoint.

In an exported SDK:

```sh
blood run voyagecheck.main --release
```

The first run uses a made-up disk and must repeat exactly. The other two read a real file at 120 ticks a second, for five seconds each.

| Measured | Background readers | Game thread reads |
| --- | ---: | ---: |
| Game thread, p50 | 0.05 ms | 0.05 ms |
| Game thread, p95 | 0.08 ms | 41.23 ms |
| Game thread, worst | 0.16 ms | 42.54 ms |
| Ticks over 4 ms | 0 | 69 |
| Read from disk | 15.0 MB | 15.9 MB |
| Peak CPU, of 1.5 MB | 1.49 MB | 1.39 MB |
| Peak GPU, of 1.0 MB | 0.999 MB | 0.999 MB |
| Longest time an asset had nothing to show | 0.26 s | 0.12 s |
| Time below the wanted level, p95 / longest | 0.69 / 1.02 s | 0.60 / 0.97 s |

Both budgets hold in every tick, and every byte handed over is checked. Results come from a shared Linux x86-64 virtual machine whose file was probably already in the system's cache, so the slow reads are the added ones. The budget holds only part of what is in view, so some assets stay below their wanted level by design.

## Limits

The flight models GPU bytes. Yard separately checks actual device uploads on Vulkan. The live Metal renderer does not use this yet. Budgets do not include the asset list itself. [Mesh pages](mesh-pages.md) and [texture mips](mips.md) keep their own budgets until they move over.
