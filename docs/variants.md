# Warm indexed Metal programs before play

For level-driven ordering, precompiled libraries, first-use draws and the current 33 ms limit, see [Cook level shaders before play](program-startup.md). The earlier device measurements below predate these checks.

Use an indexed renderer per device and compatible set of shaders. Open it with a fallback shader that uses the same vertex layout and bindings as the variants. All must implement `drawWorld` and `recordSurface` for BGRA8 with reverse Depth32Float. A pass ID names a use of this interface. It cannot change attachment formats or bind extra resources.

## Reproduce the plan

Run `blood run rakt.bench` from the repository root or `blood run prism.variants` in the [standalone SDK](visibility.md). The [manifest](../examples/consumer/prism/variants.blood) has four entries in first-use order. Slot 0 is reserved for the fallback. The two-slot result is

| Material | Pass | Result |
| ---: | ---: | --- |
| 3 | 1 | Slot 1 for both uses |
| 3 | 2 | Over budget, use slot 0 |
| 8 | 1 | Missing, use slot 0 |
| 5 | 1 | Stripped because no use is recorded |

## Loading and switching

1. Give [rakt.variants.plan](../engine/variants.blood) a version 1 manifest, nonzero build ID, 1–64 total slots and a list of unique catalog keys. Save the plan for diagnostics. Include every known dynamic path in the use list. Duplicate uses are allowed.
2. Between routes call [rakt.mac.warm_indexed](../platform/device.blood) with that manifest and the corresponding program catalog. It returns the number built. Exact matches of build, ordered resident keys and source bytes reuse the cache and return zero. The cache lives on the renderer that owns the device. Reopen the renderer to change the fallback, ABI or device.
3. A successful warmup selects the fallback. Use `select_program` before each draw. A missing key or stale build returns slot zero and selects the fallback immediately. Log the requested key with the result. The selection path takes no shader source and never calls the compiler.
4. Inspect `program_stats` for the installed build, active slot, entries, requests and misses. A replacement resets counters. An exact hit preserves them. A failed build leaves the old cache active. Only publish the new build to the game once warmup succeeds. Shut down the renderer to release all states.

### Feed fallback requests into the next cook

After a route, read `rakt.mac.program_misses` before changing the renderer. It keeps up to 64 distinct requested build, material and pass combinations in first-encounter order and counts repeat requests. Loading fallbacks are reported through `program_audit` as deferred. Successful selections perform the normal slot lookup. The log uses fixed storage and records only numeric IDs. `program_misses_dropped` counts fallback requests for keys that could not be retained after capacity was reached.

Filter rows to the nonzero build you are cooking, then append their keys to the authored `Manifest.used` list and supply the corresponding catalog entries. The usual slot and source budgets still apply. Call `clear_program_misses` at a route boundary to collect fresh feedback. Lifetime counters in `program_audit` are independent of that reset.

Run `blood run prism.variant_feedback` in the [standalone export](metal-consumer.md#check-assets-before-opening-metal). The cold selection control requests material 3 pass 2, material 8 pass 1, and material 3 pass 2 again at build 21. All three requests use slot zero. On the earlier build, `program_audit` reported three misses and only the last key, material 3 pass 2. The new rows report two attempts for material 3 pass 2 and one for material 8 pass 1. Both enter the next plan in that order, and the three selections allocate no heap memory. The fixture runs the production selection and planning paths without opening a device or measuring frame times.

## Device check

Run `blood run rakt.bench -- --metal` on an Apple Silicon desktop. The [probe](../examples/consumer/prism/variants.blood) opens the fallback, times the first program build and then repeats the same request. Two laps compare the [inspection shader](../examples/consumer/prism/material.metal) against the shaded fallback. Each selected image must repeat, and all four fallback captures must exactly match the original. Invalid source replacement must preserve the active program. Changing the build must invalidate the previous key.

The report separates base setup, empty-cache warmup, a cache hit, per-use lookup and offscreen capture in nanoseconds. Each of the eight GPU command times is in microseconds. Capture includes readback and PNG encoding. There is no presentation in this test.

The [eight-frame result](evidence/program-legacy.json) covers synchronous reuse within a process. For background work and persistence across processes, use the following path for [#68](https://github.com/notakshayp/rakt/issues/68).

## Background loading

Run `blood run prism.archive_plan` in the [standalone export](metal-consumer.md#check-assets-before-opening-metal). The portable check covers two retained programs, the fallback, byte caps, changed compiler identity and damaged data.

```json
{"ok":true,"slots":3,"stripped":1,"missing":1,"over_budget":1,"stamp_bytes":128}
```

1. Open an indexed renderer with the compatible fallback. Give [`begin_programs`](../platform/device.blood) a version 1 manifest, catalog and a `ProgramArchive`. Use a dedicated single-writer directory. Bump `compiler` when changing toolchain or options, and `build` on a game revision. A bad plan, excessive retained source bytes or busy renderer fails before any device work.
2. Use `std.tasks.PoolTasks` and the compiler-only `rakt.mac.ProgramMetal` service. Fork `prepare_programs(request,ready)` inside a scope. Pump the window and draw while the wait flag is clear. Selection returns the validated fallback until publication. The worker obtains its own device reference and uses an autorelease pool. All window and renderer calls stay on the owner.
3. Join once `ready.is_set()` is true. Joining an unstarted job immediately can let the pool run it inline. The compiler rejects this with `variant_owner`. Consume the linear result exactly once with `finish_programs(mut g,move request,move prepared)`. Successful publication switches all states together. On a failed shader, the old cache and selection survive. To abandon a request, call `cancel_programs`, then collect and finish the worker anyway to release its states. A cancelled or superseded result returns `renderer_changed`.
4. Use `select_program` as before. `program_audit` reports deferred requests during load, misses after publication and unexpected synchronous builds after the first indexed draw. `unexpected_programs` retains up to 64 attempts with build, key and sequence number. Selection performs no source lookup or compilation. See the [complete game loop](../examples/consumer/prism/program_route.blood).

### Load a large catalog

Run `blood run prism.variant_catalog --release` in the [standalone export](metal-consumer.md#check-assets-before-opening-metal). The route requests 64 programs from the end of a 65,536-entry catalog. It repeats the first key and requests one missing key. The planner retains 63 entries in first-use order and reserves slot zero for the over-budget and missing keys.

```json
{"ok":true,"catalog":65536,"retained":63,"first":65535,"last":65473,"stripped":65472,"missing":1,"over_budget":1}
```

Both warmup paths use `plan_catalog` to get the original source positions from the lookup that selected each key. The previous renderer repeated a linear search for each retained key after planning. On this fixture it compared 4,126,815 keys in those searches. The new path keeps the same 63 positions and removes those searches before dispatching the worker. This is CPU preparation for [#318](https://github.com/notakshayp/rakt/issues/318). Shader compilation and first-run frame intervals require a foreground device check.

### Share identical shader sources

The background worker prepares one library and pipeline state per byte-identical source. Each retained key still has its own slot and owns one reference to its state. The worker counts actual library creations, strict archive hits and pipeline builds. The original ordered keys, source bytes, archive identity and byte limits still apply.

Run `blood run prism.variant_aliases --release` in the standalone export. The route gives two retained keys the same Prism material shader and gives a third that shader with one additional newline. The previous worker dispatched three library jobs. The current worker plan dispatches two, with the same selection slots `[1,2,3,1]` and archive identity. The shared suite reports this under **Variant source aliases**. This portable probe counts preparation jobs before the Metal calls. Actual compiler time and first-launch pacing remain device checks for [#318](https://github.com/notakshayp/rakt/issues/318).

For device verification, build `Cache.app` as shown in [Two process comparison](#two-process-comparison), then run this single offscreen guard while no other scene is running.

```sh
printf '%s' guard > Cache.app/Contents/Resources/program-profile.txt
codesign --force --sign - Cache.app
codesign --verify --strict Cache.app
open -n -W Cache.app
jq '.aliases' prism-results/program-guard.json
```

The guard expects one library and one pipeline build from cold storage, followed by one library and one strict archive hit from warm storage. It compares captures through both slots, then verifies that the selected alias still draws the same image after cancelling preparation and after a later shader fails.

### Identity and limits

The [portable format](../engine/program_archive.blood) fingerprints the indexed ABI revision, fixed attachments, Metal device registry ID, system version hash, compiler ID, build ID, fallback source and ordered material/pass keys with exact source digests. The system version hash comes from Foundation. A stale, truncated or damaged entry is rejected before giving its data to Metal. A strict state lookup uses `MTLPipelineOptionFailOnBinaryArchiveMiss`. An incompatible driver archive causes a recorded rejection and a background build. The game supplies trusted shader sources on both runs.

Source and disk limits each accept up to 64 MiB. The source limit covers retained variants. The disk limit covers a single archive and the 128-byte BLAKE3 identity and checksum stamp. The writer checks the serialized size before replacing the entry and writes the stamp last. An oversize candidate is discarded. An interrupted write becomes a miss if the stamp no longer matches. Reserve separate space for temporary serialization, the fallback, concurrent old and new state sets, compiler scratch and opaque driver allocations. The 64-slot cap also bounds the number of resident states per set.

Both manifests use the existing Objective-C runtime and Metal device functions. Added names are `registryID`, `NSProcessInfo`, `processInfo`, `operatingSystemVersionString`, `hash`, `NSURL`, `fileURLWithPath:`, `NSArray`, `arrayWithObject:`, `MTLBinaryArchiveDescriptor`, `setUrl:`, `newBinaryArchiveWithDescriptor:error:`, `addRenderPipelineFunctionsWithDescriptor:error:`, `serializeToURL:error:`, `setBinaryArchives:` and `newRenderPipelineStateWithDescriptor:options:reflection:error:`.

## Package a compatible archive

For [#318](https://github.com/notakshayp/rakt/issues/318), place `pipelines.bin` and `pipelines.id` from a matching target build in an immutable installed game asset directory. Pass that directory as `ProgramArchive.packaged_directory` when calling `begin_programs`. Leave it empty for local caching alone. Use a separate writable cache directory. The worker prefers a valid local archive, then checks the installed pair, then prepares the route from source. Both files must be regular, within the disk budget and match the existing target and content stamp. The packaged directory only supplies input. Treat its path and contents as part of the trusted game installation.

If Metal opens a packaged archive but reports a strict pipeline miss, the worker builds that pipeline from source and leaves the installed pair untouched. The renderer continues selecting its fallback while the worker prepares the route. `finish_programs` publishes the complete set together. A failed preparation leaves the previous set available.

From the [standalone export](metal-consumer.md#check-assets-before-opening-metal), run `blood run prism.archive_package --release -- package-demo`. The command creates a fresh temporary directory at the supplied path and reports its checks before removing it. The fixture uses the 889 exact bytes of Prism's [material shader](../examples/consumer/prism/material.metal) to exercise file selection and stamp validation. Expect `selected_bytes` to be 1,017 with the 128-byte stamp. A local pair takes precedence, an incomplete local pair uses the installed copy, and wrong identity, over-budget, truncated, linked and missing inputs are refused. The tool checks file handling without loading Metal. Blood 0.0.19 cannot create links on Windows. There the linked input is checked in memory and another spelling of the installed folder stands in for a directory link, as `symlink_checked` and `directory_alias` report.

In the Linux native run the previous local-only lookup selected zero bytes with an empty cache. The packaged path selected 1,017 bytes for the same identity `1168d654580d2c3bf3cc2c01eb422d3ed0e5fa7d08199043e09d6277e4ab32a9` and left the installed pair byte-for-byte intact.

To check strict device hits, first complete the `cold` stage below on the target device. In that same export, package the generated pair and launch the explicit probe mode.

```sh
mkdir -p Cache.app/Contents/Resources/program-archive
cp prism-results/program-cache/pipelines.bin prism-results/program-cache/pipelines.id \
    Cache.app/Contents/Resources/program-archive/
printf '%s' packaged > Cache.app/Contents/Resources/program-profile.txt
codesign --force --sign - Cache.app
codesign --verify --strict Cache.app
open -n -W Cache.app
cat prism-results/program-packaged.json
```

On a matching target the probe starts with an empty writable cache and expects `packaged_archive: true`, two strict pipeline hits, zero pipeline builds and images matching the cold route. It still compiles two shader libraries from source on the worker. The receipt binds the recorded Metal device, OS, compiler, build and sources. The Linux check cannot establish compatibility across machines, driver hits or first-launch frame intervals.

## Two process comparison

Use `blood run rakt.bench -- --metal` on Apple Silicon. To isolate this check, run the following inside the standalone export. Each launch starts a new process. The cold run removes only Prism's three cache files in its results directory. The warm run reuses that directory. The guard probe uses a separate directory.

```sh
mkdir -p Cache.app/Contents/Resources Cache.app/Contents/MacOS
cp prism/Info.plist Cache.app/Contents/
cp prism/prism.metal prism/material.metal prism/elevation.metal Cache.app/Contents/Resources/
blood build prism.main -o Cache.app/Contents/MacOS/prism
for mode in cold warm guard; do
    printf '%s' "$mode" > Cache.app/Contents/Resources/program-profile.txt
    codesign --force --sign - Cache.app
    codesign --verify --strict Cache.app
    open -n -W Cache.app
    cat "prism-results/program-$mode.json"
done
```

Prism draws two laps per process at 960 × 540, aiming for 30 Hz. Each 15-frame segment selects material color, elevation, the missing key or the over-budget pass. The missing and over-budget segments use the original shading. After timing, each fixed 320 × 180 view must match the cold capture byte for byte.

| Slot 0 · Shaded fallback | Slot 1 · Material | Slot 2 · Elevation |
| --- | --- | --- |
| ![Prism in twilight](evidence/program-0.png) | ![Material colors](evidence/program-1.png) | ![Elevation contours](evidence/program-2.png) |

Apple M5, Blood 0.0.19. The archive occupies 57,952 bytes including its stamp. The two retained sources use 2,101 bytes. Both runs compiled the source libraries on the worker. Only the cold run needed pipeline compilation. A fresh installation here means an empty application archive. The system shader cache was left intact.

| Measurement | [Cold](evidence/program-cold.json) | [Warm](evidence/program-warm.json) |
| --- | ---: | ---: |
| Synchronous fallback setup | 158.957 ms | 31.405 ms |
| Request to publication, including fallback draws | 164.625 ms | 34.147 ms |
| Worker time | 154.739 ms | 6.198 ms |
| Pipeline builds / strict archive hits | 2 / 0 | 0 / 2 |
| Verified fallback draws during load | 3 | 1 |
| First material / elevation present call | 15.608 / 1.297 ms | 2.266 / 0.694 ms |
| Repeated material / elevation present call | 1.262 / 0.798 ms | 1.167 / 2.537 ms |
| Maximum selection time | 1.291 µs | 7.042 µs |
| Synchronous present p95 | 2.863 ms | 2.214 ms |
| Display interval p95 | 33.334 ms | 50.000 ms |
| Missing / over-budget requests | 30 / 30 | 30 / 30 |
| Unexpected compiles / calls over 33.333 ms | 0 / 0 | 0 / 0 |

The warm run reduced loading time and both first-use present calls. Its maximum lookup and display interval p95 regressed. Each run lacked one display timestamp, leaving 118 valid intervals. The synchronous call includes drawable acquisition and GPU wait. The display interval comes from the drawable's presentation timestamp. Two short runs cannot attribute the pacing change to the cache.

The [guard probe](evidence/program-guard.json) rejected an oversized source, a changed compiler and damaged archive bytes. A 129-byte disk cap left zero persisted bytes. Late publication after cancellation failed. A failed source replacement kept the previous material image intact. A deliberately forced synchronous build after play began recorded exactly one event for build 13, material 3, pass 1.

## Fresh export on Apple M5

The [integrated revision](https://github.com/notakshayp/rakt/commit/014b127ecb04f6397a8692c0467765d8d849500a) was exported without local build files. Blood 0.0.19 passed 243 engine tests and 239 standalone tests. Each of four signed app launches used the same Prism build with a different mode marker. [Linux CI](https://github.com/notakshayp/rakt/actions/runs/51542575875/job/159294825088) passed 86 portable checks and skipped 21, including the Metal launches.

| Measurement | [Cold](evidence/program-recheck-cold.json) | [Warm](evidence/program-recheck-warm.json) |
| --- | ---: | ---: |
| Synchronous fallback setup | 490.269 ms | 47.043 ms |
| Request to publication | 181.024 ms | 39.968 ms |
| Worker time | 169.749 ms | 13.419 ms |
| Pipeline builds / strict archive hits | 2 / 0 | 0 / 2 |
| Verified fallback draws during load | 7 | 1 |
| First material / elevation present call | 16.395 / 0.249 ms | 2.988 / 0.355 ms |
| Maximum selection time | 0.958 µs | 2.333 µs |
| Present call p95 | 2.263 ms | 2.169 ms |
| Display interval p95 | 33.333 ms | 33.333 ms |
| Valid intervals / unavailable timestamps | 119 / 0 | 118 / 1 |

The first elevation call and maximum selection time increased. All 240 selection and presentation calls finished within 33.333 ms each. Actual display intervals reached 50 ms. Each route used three slots, 2,101 retained source bytes and 57,952 disk bytes. Each recorded 30 missing-material requests, 30 over-budget requests and no unexpected compilation. The three PNGs and guard report matched the earlier files byte for byte. The [synchronous control](evidence/program-recheck-legacy.json) again verified eight draws with four fallbacks.
