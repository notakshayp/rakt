# Pooled particles

[Flare](../examples/particles/flare/plumes.blood) supplies seeds, forces, a shard mesh, four visual styles and collision-trigger rules. The game has no native rendering calls. The same immutable seeds feed gameplay, the CPU reference and a gated Metal pipeline.

## Schedule an effect

1. Use [`rakt.particles.create`](../engine/particles.blood) with one to 65,536 effects, a pool of up to one million particles, a bounded burst queue and a maximum impact delivery page size. Each burst references a zero-based effect index. Positions use integer pixels and velocities use integer pixels per fixed tick, with Y increasing upwards.
2. Give each effect a seed, origin, spread, velocity and velocity jitter, horizontal and vertical acceleration, terminal floor, life, radius, color, style and priority. Set `gameplay` only for effects that should fire collision triggers. The floor must lie below the entire spawn region. Gravity may point down or be zero. Lifetimes are 1–32 ticks. See `valid_effect` for numeric limits.
3. Call `enqueue` for each desired burst. A successful request reserves its full population. `burst_full` and `pool_full` return a rejected request to the game, increment the corresponding overflow counter and count rejected particles. `publish` creates all queued records at the current tick. A reused slot receives a fresh ID. IDs and the simulation tick refuse to wrap past 32 bits.
4. Call `advance` for the next simulation tick. It retires swept floor contacts before expiry, compacts the survivors in order and recycles dead slots. The effect's force and seed determine each path. At age `t`, position equals the seeded origin plus `velocity × t + acceleration × t × (t − 1) / 2`. A downward trajectory can cross the floor at most once. The contact reports the interpolated crossing of the last tick segment.
5. While `counters(s).pending` is positive, call `drain` and process the returned page. A terminal particle can contribute one event to a retained list of up to the pool capacity. Every page is bounded. Trying to advance or publish with outstanding events returns `events_pending` without changing the simulation tick or reusing an affected slot. The game may retry after draining. Camera state never participates in these decisions.

## Select and draw

The [portable path](../engine/particle_reference.blood) accepts a 320 × 180 orthographic view with integer origin and density from zero to 1,000. An off-screen effect keeps aging. The visibility bound covers the current and previous sample, plus the last two older samples for ribbons, expanded by particle radius. Conservative selection can keep a particle that covers no pixels. The persistent visual rank is compared with `density + floor(priority × (1000 − density) / 1000)`. High-priority effects survive more aggressive thinning.

| Kind | Coverage |
| --- | --- |
| 0 | Circular sprite |
| 1 | Planar mesh with game-authored triangles ABC and ACD in eighths of a radius |
| 2 | Round-ended trail from the previous point to the current point |
| 3 | Three-segment ribbon tapering to a one-pixel radius |

Call `reference` for additive RGB, a fragment count per pixel and diagnostics, or `png` on the result to encode an image. Per-frame overdraw is the sum of covered fragments divided by the number of touched pixels. An empty image has zero touched pixels. The benchmark aggregates these counts across the route and also reports the deepest pixel. Bounds, color saturation and coverage use the same integer rules on both backends.

## Metal and recovery

Only opt into [`open_particles`](../platform/particles.blood) when the host provides compute, indirect draw and fragment atomic capabilities. The demo opts in on Apple silicon. A missing bit returns `particle_unsupported`. Pipeline construction and the actual draw selector are checked on the device. The game can keep its `System` and call `reference` after any device error.

Install a [packet](../engine/particle_packet.blood) with `install_particles` after publishing particles. Use one renderer per system and reinstall on changing systems, even if their counts match. A tick or camera change needs only 64 bytes of constants and 256 bytes of indirect arguments and counters. Seeds occupy 16 bytes per allocated slot and effects occupy 64 bytes each. Four member lists reserve 16 more bytes per slot in total. The renderer also retains a 230,400-byte BGRA8 target and a 230,400-byte atomic overdraw buffer. Reported resident bytes are this payload, excluding driver overhead, temporary replacement overlap, constants and audit copies.

[`render_particles`](../platform/particle_submission.blood) dispatches one thread per allocated seed slot. The [compute kernel](../platform/particles.metal) reconstructs the trajectory, rejects retired slots, applies visibility and priority, then atomically appends to one of four bounded lists. Each list has its own [indirect argument record](https://developer.apple.com/documentation/metal/mtldrawprimitivesindirectarguments). The four draws use bounding triangles and integer fragment coverage. Additive blending makes compaction order irrelevant. This path targets orthographic effects, short ribbons and one planar mesh. It does not support arbitrary 3D meshes, transparent depth sorting or scene depth collision.

Capture mode blits the GPU arguments and per-pixel counts back to the CPU. `audit` checks the four draw counts, live and rejection totals, overflow, an order-independent checksum of selected IDs and every one of the 57,600 layer counts. Flare also requires an identical RGB PNG. An independent timing submission excludes the diagnostic copies and retains the fragment counter cost. It records CPU encoding time and blocking frame duration in nanoseconds and command-buffer GPU duration in microseconds. Calls are synchronous. Use `close_particles` to release graphics resources.

## Reproduce

With Blood 0.0.19, run `blood run rakt.bench` at the committed checkout. The **Particles** row records three fresh CPU processes. Each returns JSON with the dense frame and twelve traversal frames with their times, gameplay checks, pool accounting and the process peak RSS measured before the separate control replay. To reproduce just [Flare](../examples/particles/flare/route.blood) using a standalone SDK, run these commands.

```sh
set -e
stage=$(mktemp -d)
git archive HEAD examples/particles examples/consumer/kit | tar -xf - -C "$stage"
game="$stage/examples/particles"
cp -R "$stage/examples/consumer/kit" "$game/kit"
git archive HEAD LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal platform/particles.blood platform/particle_submission.blood platform/particles.metal | tar -xf - -C "$game/kit"
cd "$game"
blood check
blood test
blood build flare.route -o flare-cpu
for n in 10000 100000 1000000; do ./flare-cpu "$n"; done
```

The separate dense frame places all requested particles inside the viewport at once. It checks that the live and drawn counts both equal the requested count. Its CPU time includes creating the system, emission and rasterization.

The normal route starts with the requested population live. Tick 2 cuts away. Tick 3 reduces density to zero while retaining significant ribbons. Tick 4 restores the original view and checks that the image changed without creating any new particles. Tick 6 pans under reduced density. Every simulation step must account for all survivors, expirations and collisions. A second pass without rendering must produce the same gameplay count and ordered trigger checksum. Each size additionally refuses one burst and a two-particle pool overflow, exercises blocked ticks with pending events and reuses 32 slots without growing the pool.

For the [device trial](../examples/particles/flare/main.blood) run `blood run rakt.bench -- --metal` from the checkout on an Apple silicon desktop, or continue inside the export above.

```sh
app=Flare.app/Contents
mkdir -p "$app/MacOS" "$app/Resources"
cp flare/Info.plist "$app"
cp kit/platform/particles.metal "$app/Resources"
blood build flare.main -o "$app/MacOS/flare"
codesign --force --sign - Flare.app
codesign --verify --strict Flare.app
open -n -W Flare.app
cat flare-results/particles.json
```

The device trial destroys and reinstalls the graphics resources during the cut for each size. It requires 39 matched audits and 39 capture-free timing samples, including the three dense frames. Missing device timestamps fail the test.

## Portable results

[Linux x86-64 run](https://github.com/notakshayp/rakt/actions/runs/51539611167/job/159285080974) at `15558c8`. The [machine-readable report](evidence/flare.json) retains all frames. Live counts include off-screen and visually thinned particles. The CPU p95 includes fixed-step integration, compaction, event delivery, culling and rendering. With twelve samples the nearest-rank p95 is the maximum. Setup, PNG writes and the no-render replay are separate.

| Requested and live at start | Effects | Live on return | Live after tick 11 | Contacts delivered | Dropped events | CPU p95 (ms) | Peak RSS (bytes) |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 10,000 | 32 | 9,605 | 2,243 | 3,097 | 0 | 3.141 | 5,156,864 |
| 100,000 | 512 | 96,219 | 22,376 | 31,615 | 0 | 6.379 | 6,754,304 |
| 1,000,000 | 4,096 | 960,465 | 224,711 | 314,143 | 0 | 41.693 | 41,947,136 |

| Requested | Packet bytes | Fragments | Covered pixel samples | Mean layers | Peak layers | Maximum pending events |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 10,000 | 162,048 | 849,189 | 357,033 | 2.38 | 17 | 590 |
| 100,000 | 1,632,768 | 891,470 | 407,719 | 2.19 | 15 | 5,447 |
| 1,000,000 | 16,262,144 | 684,517 | 328,867 | 2.08 | 14 | 53,928 |

The separate stress frame drew all requested particles together, split evenly among sprites, meshes, trails and ribbons. It used the first tick, before trail and ribbon segments lengthen. The high overdraw is intentional.

| Drawn together | Fragments | Covered pixels | Mean layers | Peak layers | CPU including setup (ms) |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 10,000 | 75,000 | 29,986 | 2.50 | 14 | 1.767 |
| 100,000 | 750,000 | 50,315 | 14.91 | 46 | 14.678 |
| 1,000,000 | 7,500,000 | 53,383 | 140.49 | 283 | 137.889 |

The [captured frames](https://github.com/notakshayp/rakt/actions/runs/51538376481/job/159281054915) came from the traversal at `9ef62c1`. All traversal draw counts, selection checksums and coverage counts matched the later run that added the dense frame. The images below show the CPU output after restoring the camera. Each size uses a different emitter distribution. The rendered area covers only part of the simulated world.

| 10,000 requested | 100,000 requested | 1,000,000 requested |
| --- | --- | --- |
| ![Thirty-two effects](evidence/flare-10000-4.png) | ![512 effects](evidence/flare-100000-4.png) | ![4,096 effects](evidence/flare-1000000-4.png) |

[Initial million-particle view](evidence/flare-1000000-0.png) · [Same view after the cut](evidence/flare-1000000-4.png)

### Apple M5 sweep

The [combined desktop run](https://github.com/notakshayp/rakt/commit/f440e952a0d5e65a1ec993c77e005bb6d465d23e) on Darwin arm64 with Blood 0.0.19 used the same particle code, Metal shader and game. All 39 audits matched the CPU reference for the draw counters, selection checksum, per-pixel layers and encoded RGB. The renderer restored each system from its packet during the cut. Each frame uploaded 320 B after installation. [Raw device results](evidence/flare-metal/particles.json) include separate capture-free timings.

| Requested and live | Effects | Dense fragments | Peak layers | Dense GPU ms | Dense blocking ms | Resident bytes |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 10,000 | 32 | 75,000 | 14 | 3.447 | 4.180 | 782,848 |
| 100,000 | 512 | 750,000 | 46 | 28.676 | 28.953 | 3,693,568 |
| 1,000,000 | 4,096 | 7,500,000 | 283 | 346.974 | 350.098 | 32,722,944 |

All requested particles were drawn in each dense trial. At one million this is far outside a real-time budget. The twelve traversal samples below thin, hide and retire particles. They exclude the dense draw. The host column covers encoding. The blocking column includes command completion. With twelve samples the nearest-rank p95 is the maximum.

| Return after the cut | Host p95 ms | GPU p95 ms | Blocking p95 ms | Packet restore bytes |
| --- | ---: | ---: | ---: | ---: |
| [10,000](evidence/flare-metal/flare-10000.png) | 0.213 | 2.433 | 2.822 | 162,048 |
| [100,000](evidence/flare-metal/flare-100000.png) | 0.210 | 2.311 | 2.605 | 1,632,768 |
| [1,000,000](evidence/flare-metal/flare-1000000.png) | 0.230 | 14.375 | 15.274 | 16,262,144 |

The CPU simulation delivers gameplay events even at zero visual density. The device measures the visual workload only. See the contact totals and zero dropped events in the portable table above.
