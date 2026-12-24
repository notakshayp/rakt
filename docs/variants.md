# Warm indexed Metal programs before play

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

## Device check

Run `blood run rakt.bench -- --metal` on an Apple Silicon desktop. The [probe](../examples/consumer/prism/variants.blood) opens the fallback, times the first program build and then repeats the same request. Two laps compare the [inspection shader](../examples/consumer/prism/material.metal) against the shaded fallback. Each selected image must repeat, and all four fallback captures must exactly match the original. Invalid source replacement must preserve the active program. Changing the build must invalidate the previous key.

The report separates base setup, empty-cache warmup, a cache hit, per-use lookup and offscreen capture in nanoseconds. Each of the eight GPU command times is in microseconds. Capture includes readback and PNG encoding. There is no presentation in this test.

The cache is process-local and bounded by entry count. An atomic replacement can briefly hold two sets of programs. Loading is synchronous on the renderer owner thread. The OS shader cache can already be warm, so this cannot establish fresh-install latency. Background compilation, disk archives, memory in bytes and sustained first-encounter frame comparisons remain open in [#68](https://github.com/notakshayp/rakt/issues/68).
