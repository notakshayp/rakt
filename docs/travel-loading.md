# Reading a route from disk

## Targets set before implementation

For a route containing **128 MiB of verified output**, the target is at least **64 MiB/s**, a loading interval **under 5 seconds**, at most **16 MiB of in-flight payload storage** and **no game-thread wait above 0.5 ms**. One MiB is 1,048,576 bytes. The game keeps ticking and uses a verified lower level when a read runs late or a block fails validation.

Count bytes after successful decoding and integrity checks, once per requested block. Charge all packed and decoded buffers in flight, including pending completions. Report setup, resident assets and metadata separately. Time the interval from the first submission through the last accepted block. Report actual game-thread update durations, including nonblocking submission and completion processing. Only one timed run may be active.

## See the difference

[Watch the 12 second railway film](evidence/passage.mp4) · [Train close-up](evidence/passage-carriage.png) · [Separate game](../examples/consumer/passage/main.blood) · [Shared benchmark](../bench/passage.blood)

| Verified preview, 8 m per sample | Loaded terrain, 0.5 m per sample |
| --- | --- |
| ![The viaduct in a coarse alpine valley](evidence/passage-fallback.png) | ![Fine ridges, firs and lake reflections behind the train](evidence/passage-loaded.png) |

Both views use frame 212, the same moving train, light, water and camera. Only the source atlas changes. Compare the skyline and the trees along the bank. On the Linux CPU run, 449,903 of 921,600 pixels changed. The game renders through `rakt.spatial` at 1920 × 1080, then resolves each frame to 1280 × 720. These are offline captures after the load test. The silent film shows the loaded route at 24 frames per second. It does not measure live frame rate.

## Reproduce from a checkout

Use Blood 0.0.19. Export the game and SDK from the same revision. The SDK leaves out the engine's games and command line program.

```sh
set -e
stage=$(mktemp -d)
git archive HEAD examples/consumer | tar -xf - -C "$stage"
root="$stage/examples/consumer"
git archive HEAD LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal | tar -xf - -C "$root/kit"
cd "$root"
blood test -k railway
blood build passage.main -o train --release
./train --proof
./train --gallery
```

The proof writes four packs, an index, a small preview and a reference file under `passage-results/`. It then reads them through the worker queue, checks the atlas and runs the recovery replay. Look for `ok` true, equal `load.reference` and `load.state`, 128 accepted blocks, 134,217,728 verified bytes, zero pending jobs and zero wrong replay results. The observed Linux input was 125,958,962 packed bytes. The source and resulting atlas shared this BLAKE3 digest.

```text
b7112474cc2e2c178d76313d6196715a670e65f0d181db516ce5eedffc9b49b0
```

The earlier Linux `--proof` check with reusable lists recorded 438 ticks and 56,064 surface probes. Its `--gallery` read took 372 ticks. After splitting the sampling interval, the same proof recorded 507 ticks and 64,896 probes, with 16,391,780 peak in-flight bytes and 16,777,216 bytes of planner staging reservations. The gallery read took 483 ticks and verified 61,824 probes with 16,402,245 peak in-flight bytes. It reproduced both PNG files byte for byte. Each check used four worker tasks on one CPU with background work. Their tick counts reflect scheduling and should vary between runs.

- `./train --read` reads the existing packs again. A missing file, bad index or damaged tile must fail the full-route check. Run `./train --proof` to rebuild them.
- `./train --replay` needs no large fixture. The short replay uses real files and controls delivery ticks to test recovery.
- `./train --gallery` writes the pair above, a wide crossing and a close-up. Use `./train --film` for 288 numbered PNGs. Allow about 1 GiB of free space for both the fixtures and frames. FFmpeg only encodes the rendered pictures.

```sh
./train --film
ffmpeg -framerate 24 -i passage-results/frame-%d.png -frames:v 288 \
  -vf 'scale=in_range=full:out_range=tv:out_color_matrix=bt709' \
  -c:v libx264 -preset medium -threads 1 -crf 20 -maxrate 5900k -bufsize 7000k -pix_fmt yuv420p \
  -colorspace bt709 -color_primaries bt709 -color_trc bt709 \
  -movflags +faststart -an passage.mp4
```

## Use the queue in a game

1. Cook one independently readable page per `(asset,level)` with [`rakt.travel.cook`](../engine/travel.blood). Split larger surfaces into multiple assets. Write pages contiguously in order of travel. Use `manifest` to write the directory and `directory` to validate it before any workers start. File names come from the game.
2. Turn each block into a [residency](residency.md) level with `rakt.travel.level`. Open a store, a [queue](../engine/travel_queue.blood) and a dedicated [desk](../engine/travel_io.blood). Open the packs once in file-slot order and pass the borrowed descriptors to `worker_files`. Alternatively, `worker` opens each path on demand. Keep the inputs and desk alive until every worker joins.
3. On each tick call `residency.update`, then `travel.withdraw` to mark revoked jobs. Use `enqueue` for each new errand. Higher priorities win, then earlier deadlines, then earlier visits. The deadline tick itself is allowed. A pending job can change priority or deadline with `reprioritize`.
4. Call `pump` before `poll` so expired and cancelled work loses even if a worker has already sent a valid answer. Pass each returned parcel to `residency.accept`, including empty answers. They release the lane and let the planner cancel or retry. Transfer `uploads` to the game, then pump again to fill freed slots. Keep the last verified level while waiting.
5. Use `cancel` for an individual request. A running worker checks between 64 KiB reads and around decompression. A blocking system read already underway may finish first. A stopped request retains its lane and memory reservation until collected. On shutdown call `close`, join the workers, then `release`.

The v1 index starts with the eight bytes `RAKTLOAD`. All following fields are unsigned little-endian 64-bit integers. The header gives the version, file count and block count, followed by file sizes. A block gives visit, asset, level, file slot, offset, stored size, expanded size and the first eight bytes of each BLAKE3 digest, stored then expanded. A final eight-byte digest covers the preceding index. These checks detect damage. They do not authenticate a publisher.

The reader permits 1–64 files, 1–4,096 blocks, levels 0–15, priorities 0–255 and at most 1 MiB expanded per block. It rejects duplicate asset levels, unordered visits, gaps, overlapping spans and file size changes. Equal sizes mean a raw block. Smaller blocks must be a single complete zlib stream with exactly the declared output. The worker uses positioned reads from the same regular file descriptor it checked. It inflates into the output allocation or transfers the raw allocation directly.

## What gets measured

Run `blood run rakt.bench` from the repository root on the committed revision, or `./train` in the exported package for this one timed check. Run them separately. **Railway loading** uses three worker tasks, sixteen planner lanes and up to eight dispatched blocks. The route covers 4,096 by 2,048 metres. Each successive column of tiles runs in the opposite direction so adjacent visits stay neighbours. The queue may dispatch urgent blocks earlier.

The timed game advances a train at 19 m/s and probes all 128 tiles every tick, using the validated 512 KiB preview until each detailed tile is ready. The game writes `passage-results/trace.jsonl` after timing. Each line records tick, distance in mm, coarse and fine counts, sampled value sum, in-flight payload bytes, update cost and elapsed time at completion in ns. Worker order and tick count may vary. The loaded atlas must match a separate digest computed from the uncompressed source pages in travel order. The suite checks the trace digest, rechecks progress, deadline misses and percentiles, and decodes both PNGs to recount changed pixels.

After the clock stops, the game also reconstructs each tick using the renderer's world-space sampler and the recorded arrival time of every tile. Both the sampled sum and the number of fine and coarse tiles must match. The test changes one sum and one arrival tick separately to check that each mistake is visible.

| Field | Interpretation |
| --- | --- |
| `folder_ns`, `cook_ns` | Creating or checking the output directory, then generating, compressing and writing the game fixture. The load test begins once the files exist. |
| `setup_ns` | Exact sum of `manifest_ns` for reading and validating the index, reference and preview, `planner_ns` for the catalog, queue, channels and retained storage, and `launch_ns` for entering the task scope, launching workers and reserving the cost list. |
| `setup_allocations`, `setup_heap_bytes` | Cumulative Blood heap activity on the caller during the setup interval. This includes temporary reads and copies, so it can exceed the retained storage. |
| `update_allocations`, `update_heap_bytes`, `update_copies` | Sum of the caller's per-tick heap allocations, bytes and managed buffer copies. The game checks that each sampled span ends on the same thread where it began. Disk reads, inflation and verification of individual blocks run on workers outside these counters. |
| `metadata_bytes`, `trace_bytes` | On-disk metadata (9,288 bytes of index and 231 bytes of reference digests) and the separate post-run trace. Neither is a measurement of process memory. |
| `elapsed_ns`, `mib_s` | From the start of the first update through the tick accepting the last page, including pacing at 60 Hz. Throughput excludes setup. The five-second loading target includes both `setup_ns` and `elapsed_ns`. Both measurements exclude fixture cooking, final reference comparison, logging and captures. |
| `p50_ns`, `p95_ns`, `worst_ns`, `over_wait` | Whole game-thread updates including submission, nonblocking polls, atlas transfers and terrain probes. An update over 500,000 ns counts against the target even if the thread was doing useful work. Deliberate sleep to pace the next tick falls outside the update. |
| `missed`, `within` | Updates finishing after their 60 Hz deadline and overall target verdict. The suite rejects inconsistent results and reports an honest target miss separately from correctness. |
| `io.peak_bytes`, `staging_peak` | Peak payload reservation and the planner's own staging reservation. The latter covers requested output, including pending jobs. They overlap and are not additive. |

### Investigate a long update

Each trace row contains a `phase` object. These five consecutive wall-clock spans add up to the full `cost_ns` used for the 0.5 ms check. The time spent reading clocks and counters stays in the update. Sleeping to pace the train happens after the update.

| Span | Work on the caller |
| --- | --- |
| `plan_ns` | Start the sample, move the viewer, rank assets and issue new requests. |
| `dispatch_ns` | Withdraw invalid work, queue new requests, offer jobs to the workers. |
| `accept_ns` | Collect ready replies without waiting and pass them to the planner. |
| `publish_ns` | Move payloads into the atlas, refill the queue and check the budgets. |
| `sample_ns` | Probe all 128 terrain tiles, append the tick and finish the heap sample. |

When publication is slow, read three intervals inside `publish_ns`.
`atlas_ns` covers collecting the uploads, checking and moving their payloads
and recording their first visible tick. `refill_ns` covers the second queue
dispatch. `audit_ns` covers reconciling residency and checking the in-flight
byte limit. Two extra clock reads separate the intervals. Both stay inside
publication and the complete update still has a 500,000 ns limit.

The benchmark verifies that these intervals add up to `publish_ns` on every
tick and independently checks the peaks `worst_atlas_ns`, `worst_refill_ns`
and `worst_audit_ns`. The three peaks need not occur together. To diagnose
an individual wait, read its trace row instead of adding the peaks.

The sampling span includes two shorter intervals. The first,
`probe_ns`, ends when the game has read one moving texel from every
page. The second, `trace_ns`, covers checking the detail count, appending
the record and reading the thread and memory counters. The two add up to
`sample_ns`. Adding them again to the full update would double count
the work. The benchmark rejects a missing or inconsistent interval and
checks that the per-tick `copies` add up to `update_copies`.
It also recomputes `worst_probe_ns` and `worst_trace_ns` individually.
The two maxima can occur on different ticks.

In each row `asks` counts newly requested pages and `received` counts accepted replies. The suite reconciles these with the detailed tile count, checks the sixteen request lanes and eight active job slots and verifies that the per-tick `allocations` and `heap_bytes` add up to the reported totals. Each active page reserves exactly 1 MiB of output plus a compressed input shorter than 1 MiB. After refilling the queue, a nonempty backlog with zero reserved bytes is invalid. For ticks drawing only the preview, the suite independently samples the on-disk `coarse.bin` in travel order. The game checks all ticks, including those with mixed detail. An untimed proof still records requests, receipts and heap traffic. It sets every duration to zero.

The planner reserves one sorting slot per asset on open. The game calls `update_into` and `uploads_into` with lists reserved for sixteen entries each. Accepted payloads move into the atlas before the list is cleared for the next tick. The game also reserves 2,048 snapshots and 2,048 update durations at setup. The earlier check used 433 Blood allocations totalling 1,541,481 bytes on the caller. Recording the two sampling spans and a buffer copy count added 24 bytes per snapshot, or 49,152 bytes at setup. That proof and gallery each recorded 433 caller allocations totalling 1,590,633 bytes at setup and zero allocations or buffer copies in the updates.

The three publication intervals use another 24 bytes per snapshot. An
untimed release proof recorded 433 setup allocations totalling 1,639,785
bytes. It verified 93,184 terrain probes over 728 ticks, reproduced the
same atlas and recorded zero caller allocations or managed buffer copies
during updates. Tick counts vary with worker scheduling. These counters
exclude worker heaps, the runtime and the later JSON encoding, reference
checks and image generation.

To inspect slow ticks in a timed run, save the game output and select those rows with the optional `jq` tool.

```sh
BLOOD_THREADS=4 ./train > run.json
jq '.load.clock' run.json
jq -c 'select(.cost_ns > 500000) | {tick, cost_ns, phase}' passage-results/trace.jsonl
```

The trace locates time lost during an update. Wall-clock samples include interruptions by the operating system. A long span alone cannot distinguish preemption from work performed by that thread.

The [18-tick replay](../examples/consumer/passage/replay.blood) jumps away from a requested level, flips a byte in a second asset and delays a third past its deadline. The damaged file is restored before retry. The expected level table and source bytes are checked on every tick. The Linux run recorded one cancellation, one damaged block, one expiry, two retries, two recoveries, nine fallback ticks and zero wrong results. A second run matched exactly. Deliberately reversing priorities sent detail first and changed the dispatch digest, which the control caught.

```console
$ ./train --replay
{"cancelled":1,"expired":1,"damaged":1,"retries":2,"recovered":2,"fallback_ticks":9,"wrong":0,"first_level":0,"repeat":true,"priority_caught":true,"state":"87b94855ceca6c4fe84c11a44ebb447f244ff0e747d29505a74879a82e3bb585"}
```

## Observed loading and update times

Three consecutive release runs of the separate game at `47ce146` on Linux x86-64 used four workers on an AMD EPYC 9V45 virtual host with a four-CPU quota. The files had just been written to an overlay filesystem. This measures a warm-cache route. Each run verified 128 MiB in 18 game ticks, checked 2,304 terrain probes, matched the full atlas digest and peaked at 16 MiB of staged output.

| Run | Total with setup ms | Verified MiB/s | Update p50 ms | Update p95 ms | Worst ms | Above 0.5 ms | Missed 60 Hz |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 286.380 | 451.56 | 0.0660 | 0.0728 | 0.0728 | 0 | 0 |
| 2 | 287.446 | 451.59 | 0.0657 | 0.1583 | 0.1583 | 0 | 0 |
| 3 | 286.651 | 450.71 | 0.0689 | 1.4663 | 1.4663 | 6 | 0 |

The throughput and total loading targets held for all three runs. Run 3 missed the per-update target six times. No 60 Hz deadline was missed. At 18 samples the nearest-rank p95 is the slowest update. Physical disk and MacBook Air results remain open.

The six long updates occurred on ticks 11, 13, 14, 16, 17 and 18. The slowest was tick 14 at 1,466,277 ns. Even the last tick, which accepted only three pages, took 568,782 ns. This revision recorded one time per tick, so it cannot attribute those delays to a particular operation. Those observations motivated the separate spans and reusable lists above. The full-update threshold remains 500,000 ns.

### Six runs with reusable lists and per-stage traces

The same AMD EPYC 9V45 virtual host ran [65ad494](https://github.com/notakshayp/rakt/commit/65ad494239c759a4b720ab9b45aff057792d1496) six times consecutively with `BLOOD_THREADS=4` and an affinity of four logical CPUs. All runs used the release game and the warm overlay filesystem. Each read 125,958,962 bytes, verified 128 MiB, matched the source digest and showed 449,903 changed pixels. In-flight payload storage reached at most 16,381,617 bytes. Each run reserved 16,777,216 bytes of staging space at peak.

| Run | Ticks | Setup ms | Total with setup ms | Verified MiB/s | Update p50 ms | Update p95 ms | Worst ms | Above 0.5 ms | Missed 60 Hz |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 18 | 2.274 | 285.750 | 451.54 | 0.0618 | 0.0949 | 0.0949 | 0 | 0 |
| 2 | 17 | 2.990 | 269.787 | 479.77 | 0.0706 | 0.1596 | 0.1596 | 0 | 0 |
| 3 | 17 | 3.182 | 269.967 | 479.79 | 0.0684 | 3.3010 | 3.3010 | 1 | 0 |
| 4 | 31 | 2.366 | 502.927 | 255.71 | 2.7981 | 15.3317 | 19.2102 | 21 | 2 |
| 5 | 18 | 2.841 | 286.290 | 451.58 | 0.0667 | 0.0796 | 0.0796 | 0 | 0 |
| 6 | 22 | 3.183 | 353.336 | 365.55 | 0.2015 | 7.2490 | 10.1742 | 7 | 0 |

Checking the output directory took 0.028–0.456 ms and cooking the files took 758.3–980.0 ms before loading. Setup then spent 0.395–1.000 ms reading the manifest and preview, 0.016–0.098 ms preparing the planner and 1.860–2.647 ms launching the workers and reserving sample storage. Each setup recorded 433 caller allocations totalling 1,541,481 bytes. All 123 game updates recorded zero additional caller allocations.

Throughput, total time and payload bounds held in all six runs. Only runs 1, 2 and 5 met every target. Of 29 updates over 0.5 ms, 27 spent their longest span sampling the terrain and finishing the trace, one dispatching and one publishing. Run 4 missed its 60 Hz deadline on ticks 10 and 19. Tick 19 spent 18.446 ms of its 19.210 ms in the sampling span. These intervals include possible scheduling delays. The per-update target remains open.

### Does refilling the queue interrupt the game?

A separate Linux x86-64 diagnostic used the [same workload](https://github.com/notakshayp/rakt/commit/65ad494239c759a4b720ab9b45aff057792d1496), four logical CPUs and the same warm filesystem. It varied the worker tasks and pool width together, and ran the second queue refill before or after the 128 terrain probes. The first dispatch stayed in place. Every run kept the complete 0.5 ms update and 60 Hz deadline checks.

To separate time executing on the caller from time off the CPU, the diagnostic read Linux `CLOCK_THREAD_CPUTIME_ID` and `getrusage(RUSAGE_THREAD)` immediately outside each update. The refill duration was part of publication. Those platform-specific reads were confined to the experiment. The CPU interval brackets the wall interval and can be slightly longer. Eight extra 64-bit fields per reserved snapshot added 131,072 bytes at setup.

| Round | Workers | Refill | Ticks | Setup ms | Total ms | MiB/s | Update p50 ms | p95 ms | Worst ms | Over 0.5 ms |
| ---: | ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 4 | Before | 19 | 3.457 | 303.602 | 426.46 | 0.0637 | 0.1720 | 0.1720 | 0 |
| 1 | 4 | After | 18 | 2.511 | 285.960 | 451.58 | 0.0735 | 5.4358 | 5.4358 | 4 |
| 1 | 3 | Before | 18 | 2.862 | 286.308 | 451.58 | 0.0561 | 0.2166 | 0.2166 | 0 |
| 1 | 3 | After | 18 | 2.968 | 286.444 | 451.54 | 0.0619 | 3.3761 | 3.3761 | 1 |
| 2 | 4 | After | 17 | 3.151 | 269.942 | 479.78 | 0.0570 | 0.1628 | 0.1628 | 0 |
| 2 | 3 | After | 19 | 2.776 | 302.893 | 426.50 | 0.0650 | 2.5581 | 2.5581 | 3 |
| 2 | 4 | Before | 17 | 2.846 | 269.623 | 479.80 | 0.0589 | 0.1440 | 0.1440 | 0 |
| 2 | 3 | Before | 18 | 3.773 | 293.264 | 442.16 | 0.0669 | 4.9220 | 4.9220 | 2 |
| 3 | 3 | After | 17 | 2.578 | 269.358 | 479.80 | 0.0702 | 0.1572 | 0.1572 | 0 |
| 3 | 3 | Before | 21 | 2.423 | 335.943 | 383.78 | 0.0540 | 0.2624 | 1.4983 | 1 |
| 3 | 4 | After | 17 | 2.617 | 269.430 | 479.74 | 0.0578 | 0.0714 | 0.0714 | 0 |
| 3 | 4 | Before | 20 | 2.963 | 319.773 | 404.03 | 0.1402 | 2.8557 | 3.1324 | 5 |
| 4 | 3 | Before | 17 | 2.335 | 269.176 | 479.69 | 0.0786 | 0.1262 | 0.1262 | 0 |
| 4 | 4 | Before | 18 | 3.701 | 287.148 | 451.58 | 0.0714 | 0.9854 | 0.9854 | 2 |
| 4 | 3 | After | 18 | 2.374 | 285.841 | 451.55 | 0.0573 | 0.0920 | 0.0920 | 0 |
| 4 | 4 | After | 19 | 2.612 | 302.754 | 426.46 | 0.0787 | 4.6942 | 4.6942 | 3 |

Every run read 125,958,962 bytes, verified 128 MiB, repeated the exact atlas digest and changed 449,903 pixels in the visual control. Peak in-flight bytes were at most 16,370,983. Peak staging was 16 MiB. Before loading, the output directory check took 0.017–0.303 ms and file creation took 888.5–1,164.8 ms. Setup spent 0.361–0.687 ms on the manifest and preview, 0.018–0.231 ms on the planner and 1.827–3.251 ms on launch and sample storage. Its 433 caller allocations totalled 1,672,521 bytes with three tasks or 1,672,553 with four.

No update allocated on the caller or missed the 60 Hz deadline. Each configuration exceeded the 0.5 ms limit in two runs of four. Of 291 updates, 21 exceeded the limit. Four tasks produced 7 misses in 74 updates with the earlier refill and 7 in 71 with the later one. Three tasks produced 3 in 74 and 4 in 72 respectively. Neither change reliably met the target.

Twenty slow updates used over 0.5 ms of caller CPU time. The largest span in all twenty was the combined terrain and trace step. The slowest update took 5.436 ms with 5.329 ms of caller CPU time. One exception to that pattern occurred on tick 3 of round 1 with four tasks and the later refill. Publication took 2.900 ms of the 2.929 ms update. The thread used only 0.055 ms of CPU and recorded one involuntary context switch.

The diagnostic counted an involuntary switch in eight slow updates and one other update. It saw no voluntary switches or page faults during the updates. A switch alone cannot explain the remaining time. The separate `probe_ns` and `trace_ns` counters above address that ambiguity.

The revised sampler borrows the terrain and preview pages directly from their atlases. It still checks each page length and reads one moving texel per tile on every tick. The [previous sampler with the same counters](https://github.com/notakshayp/rakt/commit/0b703286f2b389fa084e317b863afe0056f4cbd7) and the revised version both recorded zero managed buffer copies in untimed tests. This count alone does not show a speed improvement.

### Six alternating pairs with direct page access

On the same Linux virtual host with four logical CPUs, four workers and
warm files, six pairs alternated which sampler ran first. Each update
still sampled all 128 pages. The [direct page version](https://github.com/notakshayp/rakt/commit/78984e0b8a16ea150bc1a74a0026a3d0d9c96540)
and the previous sampler each met the full update budget in five runs.
Each run had 17 or 18 ticks, so nearest-rank p95 equals the worst update.

| Pair | Previous ticks | Direct ticks | Previous worst ms | Direct worst ms | Previous over 0.5 ms | Direct over 0.5 ms |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 17 | 17 | 0.0819 | 0.1569 | 0 | 0 |
| 2 | 18 | 17 | 0.1337 | 4.3252 | 0 | 3 |
| 3 | 17 | 18 | 4.1767 | 0.2161 | 1 | 0 |
| 4 | 17 | 18 | 0.1249 | 0.3207 | 0 | 0 |
| 5 | 17 | 18 | 0.1394 | 0.2654 | 0 | 0 |
| 6 | 17 | 17 | 0.0977 | 0.1258 | 0 | 0 |

All twelve runs verified the same 128 MiB atlas from 125,958,962 bytes,
changed 449,903 pixels in the control and met every 60 Hz deadline. They
took 269.198–287.810 ms including setup at 451.45–479.80 verified MiB/s
during loading. In-flight bytes peaked at 16,370,983. Each update recorded
zero caller allocations and zero managed buffer copies.

One of 103 previous updates exceeded the limit. It spent 4,146,472 ns
publishing. Three of 105 direct updates exceeded the limit, all in pair 2.
Tick 2 spent 932,164 ns planning. Ticks 10 and 11 spent 2,017,884 and
4,296,422 ns publishing. The direct sampler's longest terrain probe span
was 90,247 ns and its longest trace span was 390 ns. The paired runs do
not establish a speed gain. They predate the extra publication counters,
so they cannot separate page movement from refill or residency checks.

### Publication checks in six alternating pairs

Six pairs compared the [direct sampler](https://github.com/notakshayp/rakt/commit/78984e0b8a16ea150bc1a74a0026a3d0d9c96540)
with [two extra clock reads inside publication](https://github.com/notakshayp/rakt/commit/25e2c4f4e966908bc057b11526e4c958876d4e4e).
The game ran in release mode on the same AMD EPYC 9V45 Linux virtual
host with four logical CPUs, four worker tasks and warm files.
The [raw reports and ticks](evidence/railway-publication.jsonl) are in
execution order, one run per line. The original ran first in odd pairs.
Each version used the same 500,000 ns limit on the complete game update.

| Pair | Publication spans | Ticks | Total with setup ms | MiB/s | Update p50 ms | p95 ms | Worst ms | Over 0.5 ms | Missed 60 Hz |
| ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | Original | 24 | 387.268 | 333.81 | 0.0551 | 0.1270 | 9.0718 | 1 | 0 |
| 1 | Split | 18 | 288.262 | 451.59 | 0.0638 | 0.0852 | 0.0852 | 0 | 0 |
| 2 | Original | 33 | 548.067 | 239.87 | 0.5305 | 23.5059 | 32.9255 | 17 | 5 |
| 2 | Split | 18 | 286.606 | 451.53 | 0.0673 | 0.1762 | 0.1762 | 0 | 0 |
| 3 | Original | 18 | 286.139 | 451.57 | 0.0673 | 0.2507 | 0.2507 | 0 | 0 |
| 3 | Split | 18 | 286.630 | 451.54 | 0.0731 | 0.1802 | 0.1802 | 0 | 0 |
| 4 | Original | 18 | 286.325 | 451.60 | 0.0661 | 0.2721 | 0.2721 | 0 | 0 |
| 4 | Split | 18 | 286.391 | 451.32 | 0.0737 | 0.1515 | 0.1515 | 0 | 0 |
| 5 | Original | 18 | 287.167 | 451.58 | 0.0693 | 0.3522 | 0.3522 | 0 | 0 |
| 5 | Split | 18 | 285.824 | 451.54 | 0.0738 | 0.1375 | 0.1375 | 0 | 0 |
| 6 | Original | 20 | 319.871 | 403.94 | 0.0724 | 0.4049 | 1.9073 | 1 | 0 |
| 6 | Split | 18 | 287.286 | 451.56 | 0.0676 | 0.0973 | 0.0973 | 0 | 0 |

All twelve runs read 125,958,962 bytes, verified 128 MiB and matched
the original atlas and capture pair. Each recorded 449,903 changed
pixels. In-flight payload peaked at 16,383,494 bytes, with at most
16,777,216 bytes reserved for staging. The 239 updates made zero caller
allocations and zero managed buffer copies.

The original exceeded 0.5 ms in 19 of 131 updates. Terrain probes took
the longest in 17, planning in one and publication in one. In pair 2
the original missed five 60 Hz deadlines. Its slowest update took
32,925,533 ns including 30,141,594 ns for terrain probes. The original's
9,037,099 ns publication interval in pair 1 has no internal timestamps.

All 108 instrumented updates met the wait and deadline limits. The
largest measured intervals were 10,746 ns for moving pages, 137,836 ns
for refilling the queue and 1,622 ns for checking residency and the byte
budget. These are separate maxima. No long publication event occurred
in the instrumented runs, so the cause of the earlier wait remains
unknown. The extra readings do not establish a speed improvement or a
reliable deadline guarantee.

### Four further pairs with the same binaries

The [next eight reports and all 141 ticks](evidence/railway-rematch.jsonl)
use the same builds, workload, warm filesystem and alternating order.
This repeat keeps the earlier six pairs separate.

| Pair | Publication spans | Ticks | Total with setup ms | MiB/s | Update p50 ms | p95 ms | Worst ms | Over 0.5 ms | Missed 60 Hz |
| ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | Original | 17 | 269.861 | 479.74 | 0.0687 | 0.1247 | 0.1247 | 0 | 0 |
| 1 | Split | 18 | 286.717 | 451.55 | 0.0635 | 0.1387 | 0.1387 | 0 | 0 |
| 2 | Split | 17 | 269.286 | 479.74 | 0.0744 | 0.1296 | 0.1296 | 0 | 0 |
| 2 | Original | 18 | 287.284 | 450.42 | 0.0737 | 0.3004 | 0.3004 | 0 | 0 |
| 3 | Original | 18 | 286.323 | 451.56 | 0.0703 | 0.2317 | 0.2317 | 0 | 0 |
| 3 | Split | 17 | 269.575 | 479.79 | 0.0599 | 0.1612 | 0.1612 | 0 | 0 |
| 4 | Split | 18 | 287.423 | 451.59 | 0.0602 | 0.0838 | 0.0838 | 0 | 0 |
| 4 | Original | 18 | 285.800 | 451.60 | 0.0598 | 0.0927 | 0.0927 | 0 | 0 |

The 71 original updates peaked at 300,430 ns. The 70 instrumented
updates peaked at 161,219 ns. Every update met both time limits, with
zero caller allocations and zero managed buffer copies. Page transfers,
queue refill and residency checks took at most 30,837, 130,051 and
24,528 ns respectively. These maxima can occur in different updates.
The peak in-flight payload was 16,386,371 bytes. Every run again read
125,958,962 bytes, verified the 128 MiB atlas, matched both captures
and reported 449,903 changed pixels.

Across both sets the original missed the wait limit 19 times in 202
updates and missed five 60 Hz deadlines. All 178 instrumented updates
met both limits. The repeat also ran clean with the original binary.
The cause of the earlier delays is still unresolved.

## Reading the same packs from storage

From the exported Linux package, run `./train --proof` once, then run each
measurement on its own.

```sh
blood build packread.main --release -o storage
BLOOD_THREADS=4 ./storage
```

`packread` flushes the four test files and requests
[POSIX_FADV_DONTNEED](https://man7.org/linux/man-pages/man2/posix_fadvise.2.html)
on just those descriptors. The hint can be ignored. The game also records
the increase in [Linux process read_bytes](https://man7.org/linux/man-pages/man5/proc_pid_io.5.html)
around loading the existing route. This counter covers the process and can
include metadata, readahead or unrelated file faults. It cannot identify
the host's physical disk or prove every byte came from that medium.

The **Railway storage reads** row checks the same source state, setup,
deadlines, bytes, probes and trace as the freshly written route. It keeps
`passage-storage.jsonl` separately. Missing accounting or unsupported
advice is a skip. Fewer observed storage bytes than packed bytes also
leaves the storage claim unverified. A wrong state or trace fails the row.
The original `clock.within` flag still records a time miss independently
of correctness.

### Choosing the number of workers

A Linux x86-64 AMD EPYC 7763 guest used four logical CPUs, an overlay
volume of 32 GiB and Blood 0.0.19 release builds. Ten interleaved runs per
task count each requested a fresh discard of the four packs. Every run
reported 125,964,288 storage bytes, read 125,958,962 packed bytes, verified
134,217,728 output bytes and matched the same atlas. All update allocation
and buffer copy counters were zero.

| Worker tasks | Median MiB/s | Longest setup plus load | Updates over 0.5 ms | Missed 60 Hz deadlines | Runs meeting all targets |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 2 | 320.44 | 587 ms | 16 of 264 | 0 | 8 of 10 |
| 3 | 403.99 | 472 ms | 7 of 211 | 0 | 9 of 10 |
| 4 | 451.50 | 419 ms | 20 of 195 | 2 | 7 of 10 |

The game uses three workers to leave room for the game thread on four
cores. All seven updates over budget in that configuration occurred in
one run, peaking at 10.275 ms. Peak in-flight payload was 16,386,371 bytes.
The shared host still shows long individual updates. These samples give
no guarantee of the 0.5 ms limit on other runs.

## Following a level into the game

Copy the repository's `docs/evidence/ember.wav` to `ember.wav` in the
exported package. From that directory run the CPU version first. Linux
with the Vulkan loader, development libraries, validation layer and
glslang can also run the last command without a window.

```sh
blood build yard.delivery --release -o delivered
./delivered
VK_LAYER_VALIDATE_SYNC=1 blood run deliverycheck.main --release
```

[Yard](../examples/consumer/yard/delivery.blood) cooks its glTF banner,
texture, clip and recording into two files. Two workers use the travel
queue while the planner advances. The first sound read is delayed by 6 ms
and points to a damaged copy. It must fail without publishing audio. A
retry after three ticks reads the intact copy. The game rejects an old
upload ticket after a simulated full ring. It then checks the rendered
mesh, plays 60 animation poses and feeds the mixer 24,000 frames in
400-frame windows. The complete transforms and stereo samples must match
a second playback from the unstreamed asset bank.

The [Vulkan check](../examples/consumer/deliverycheck/main.blood) refuses
a short destination, then writes the two verified spans directly to mapped
coherent buffers. The [page kernel](../engine/asset_delivery.blood) reads
the interleaved mesh and samples the first mip at each vertex. One compute
dispatch prepares an ordinary indexed draw on the device. A red banner
and a green replacement must match the CPU in all 115,200 pixels with
exactly 1,800 changes. The llvmpipe software device passed both draws
with 11,768 bytes uploaded and zero validation messages.

## Limits

The first railway row reads freshly written files. The second measures
Linux guest storage separately. Worker tasks use positioned reads in the
Blood pool and may share a core. The route retains the four descriptors
through worker shutdown. Replacing a pathname leaves the open file in
use. Use the path worker when a repair should take effect on the next read.

The 16 MiB limit covers packed and decoded page buffers through collection.
It excludes allocator overhead, decoder scratch space, task stacks,
metadata, the filesystem cache and resident data. The 128 MiB railway
atlas and its preview stay on the CPU. Yard demonstrates the separate
renderer, player and mixer handoff with one level per asset, an opaque
unlit draw, a 1 MiB limit per page and a 512 KiB payload queue. Its
synchronous readback checks correctness outside railway timing. Physical
disk and GPU measurements, the MacBook Air, Metal, Windows and sustained
live rendering while loading remain unverified.
