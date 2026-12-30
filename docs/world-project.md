# Ridge · a packaged 64 km² world

A survey pilot must find a clearing on a newly raised ridge. [Ridge](../examples/consumer/yard/ridge.blood) supplies the flight plan and controls. The [world API](../engine/world_project.blood) builds a watershed, places trees and draws through the shared spatial renderer. [Tuning](../engine/world_project_tuning.blood) runs the same poses at every permitted detail level. The standalone package depends only on the exported Rakt SDK.

## Build and play

Use Blood 0.0.19 on Linux x86-64 with `lscpu`, on Apple Silicon with `sysctl` or `system_profiler`, or on Windows x86-64 with `reg`. The benchmark uses the same release compiler and game entry. Use a new writable directory for each experiment. The game overwrites its own reports and images there.

```sh
set -e
rev=$(git rev-parse --verify HEAD)
stage=$(mktemp -d)
git archive "$rev" examples/consumer | tar -xf - -C "$stage"
root="$stage/examples/consumer"
git archive "$rev" LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal | tar -xf - -C "$root/kit"
cd "$root"
blood build yard.ridge --release -o ridge
mkdir "$stage/play"
cp ridge kit/LICENSE yard/ridge.json yard/clearing.json "$stage/play/"
cd "$stage/play"
./ridge host
./ridge tune
./ridge replay
./ridge geometry
./ridge W
./ridge WWDDWW
```

The host command reads the platform, kernel, CPU and processor count without timing the game. When macOS restricts the CPU queries, Rakt asks for the mini hardware profile, extracts only the chip name and processor total, and discards the response. The utility has 30 seconds to gather information and the child has 35 seconds to finish. One retry covers a slow launch. Missing observations still fail the probe. The Metal path obtains its own device name separately.

The two independent input runs begin 500 m west and 1,000 m south of the marker. Each **W**, **A**, **S** or **D** advances 250 m north, west, south or east. A flight accepts up to 96 moves inside the inner 7 km square. The first run should miss and the second should find the origin. Each writes the final view to `flight.png`. This is a headless game with discrete commands and image output.

## Author a project

1. Start with the [typed recipe](../examples/consumer/yard/ridge.json). Decode it into `rakt.world_project.Spec`. The [terrain recipe](watersheds.md) owns its seed, signed origin, grid, relief, erosion, outlets, landmarks and brushes. This seed uses 160 × 160 cells at 50 m, split into 256 tiles with 25,921 unique vertices. The span includes both edges from −4,000 to +4,000 m on X and Z.
2. Supply packed RGB colors, canopy height in metres, tree line in centimetres and density in percent through `Biome`. Every eligible cell gets one seed-dependent placement test. A circular exclusion covers tree centres including the boundary. It leaves ground in place. Terrain shading uses elevation and slope.
3. Set `bounds.max_level` from 1 through 3. Set per-frame limits `max_changed_px` and `max_lost_px` between 0 and 57,600. List one to sixteen hardware targets with exact platform, backend, width, height, p95 nanoseconds and RSS bytes. A nonempty CPU name restricts a target to that reported processor. An empty name accepts any CPU on that platform.
4. Call `generate` to materialize the baseline. Pass the [separate change](../examples/consumer/yard/clearing.json) to `edit`, then `generate` on the returned candidate. Keep the baseline to undo the terrain edit. The example raises a 700 m radius by up to 230 m and clears a 530 m radius. A control applies the exclusion alone, checking every unchanged height and every expected tree removal. Removed trees must equal the increase in the excluded count. The full edit then checks the regenerated vertex and vegetation data for changes and every retained tree against all exclusion disks. The two counts can differ because a raised site can exceed the tree line before exclusions run.
5. Use `probe` for the running host. Pass the edited world, its spec, host and a fixed list of 1–512 cameras to `tune`. Keep the returned `Choice`. Apply it with `apply(world,choice,choice.prior,false)`. Undo with `apply(world,choice,choice.best,true)`. A different project digest, wrong active level or out-of-range choice fails. `render` takes a generated world, camera and approved level and returns a 320 × 180 CPU view.

The packaged game accepts edits through these two JSON inputs. Run `tune` after changing either. The original files stay in place. The game binds the retained setting to the edited project and stores the original project hash, route hash and 24 PNG hashes in `selection.json`. `replay` starts fresh, regenerates the project, checks the saved frames and renders the same route with the restored setting. A stale selection fails with exit 4. Keep the project, edit and selection together to repeat the decision without retiming.

## Interpret the evidence

The benchmark launches a clean four-file release. Run `blood run rakt.bench` from a committed checkout. The run directory retains `ridge/evidence.json`, the package, selection and PNGs. Read **World project** in the suite report for the initial, cleared and raised inventory snapshots, generation times, CPU model, kernel, logical processor count, route, memory, defect counts and replay. The separate **Ridge** rows check the hardware budgets.

| Level | Work submitted |
| ---: | --- |
| 0 | All terrain cells and trees |
| 1 | Cull tiles outside the camera using conservative bounds that include the canopy |
| 2 | Cull tiles and retain about half the trees |
| 3 | Cull tiles and retain about a quarter of the trees |

Two crossing flights contribute 12 poses each. After one warmup per level, each pose is visited twice. The second lap reverses the order of the levels. On the CPU each candidate gets 48 measured draws covering view allocation, visibility, geometry and rasterization. Reference draws, comparisons, PNG encoding, setup and disk access are outside those times. Reported p50, p95 and p99 use nearest ranks. With 48 frames the p99 equals the maximum. RSS is the process high-water mark after tuning, including both worlds and the comparison buffers.

A pixel changes if any of color, object ID or depth differs from the unculled edited world. A lost pixel has become background. Each candidate compares 2,764,800 pixels. The fastest accepted p95 wins, with lower levels winning ties. The checked-in limits require zero changed pixels. Both thinning levels must show visible defects. At poses 5 and 17, `before-*.png` shows the original terrain, `full-*.png` the edited full-detail view, and `after-*.png` the retained view. Both edits must change the image. The retained and edited full-detail files must match byte for byte.

The `comparison.outcomes` list follows `targets` in order. Missing observations, different processors, platforms, backends and resolutions produce `skipped`. Exceeding either budget produces `missed`. Only observed values inside both budgets produce `met`. A CPU result gives no Metal, display cadence or interactive window performance result. Timings vary with host load.

## Verify indexed geometry

The same terrain cells and canopy faces supply the [indexed export](../engine/world_geometry.blood). `geometry` packs one vertex table with material IDs, a background triangle, all triangle indices, tile ranges and two thinner index lists. `indices` selects the requested level and camera. `verify_geometry` independently emits the software renderer's visible faces and expands the selected index list back to ordered vertices. Every position bit, color and ID must agree.

The release command `./ridge geometry` checks four levels at all 24 poses and refuses an out-of-bounds level. Read **Ridge geometry** in the portable report. One [Linux x86-64 run](https://github.com/notakshayp/rakt/actions/runs/51539697802/job/159285369076) reconstructed 96 streams, measured 5,271,388 vertex and index bytes and counted 1,931,256 / 818,080 / 674,408 / 601,736 triangles across the routes in level order. These are CPU submission checks.

## Run Ridge on an Apple M5

Use a graphical session on an Apple M5 with the Apple command-line tools. Keep the machine awake and run one timed scene at a time. From a clean committed checkout, run `blood run rakt.bench -- --metal`. This includes the separate 320 × 180 CPU release. Use `--desktop` instead of `--metal` if the launcher needs manual opens. Open the named apps when prompted. Portable mode on an Apple Silicon Mac builds Ridge.app and leaves the launch unmeasured.

To reproduce just the GPU application, use the clean export above. The Ridge package supplies the game settings, steering and two crossing camera routes. The [native entry](../examples/consumer/ridge_metal/main.blood) imports these from Yard. The shader and device logic belong to the SDK.

```sh
cd "$root"
mkdir -p "$stage/Ridge.app/Contents/MacOS" "$stage/Ridge.app/Contents/Resources"
cp ridge_metal/Info.plist "$stage/Ridge.app/Contents/"
cp kit/LICENSE kit/engine/world_project.metal yard/ridge.json yard/clearing.json "$stage/Ridge.app/Contents/Resources/"
printf '%s\n' WWDDWW > "$stage/Ridge.app/Contents/Resources/controls.txt"
blood build ridge_metal.main --release -o "$stage/Ridge.app/Contents/MacOS/ridge"
cd "$stage"
codesign --force --sign - Ridge.app
codesign --verify --strict Ridge.app
open -n -W Ridge.app
cat Ridge-results/result.json
```

Find `Ridge-results` beside the app, or under the run directory when using the suite. It contains the successful flight and miss images, six matched pose images, reversible `selection.json` and `result.json`. The app reads the packaged controls, flies the retained level, and also tries `W` as a miss. The supplied controls must find the marker. To try a different move sequence, write it before signing a fresh test app.

### Read the device evidence

- [Device tuning](../engine/world_project_gpu.blood) uses `start`, `upload`, `draw`, `tune_device` and `stop` with a dedicated device and per-project geometry. The [shared Metal shader](../engine/world_project.metal) uses the indexed renderer's camera record. The first vector's fourth component holds the target height for the sky gradient. Terrain and trees use the same world positions and color words as the CPU. The [offscreen target](../engine/world_target.blood) stores BGRA8 with visible IDs in alpha and separate depth testing.
- The native check uses 1920 × 1080 pixels. Each level has one warmup and two laps of 24 poses in opposite level orders. Frame time includes index selection, upload, encoding and waiting for GPU completion. GPU time uses the command buffer start and end timestamps. Image readback, visual comparison, PNG encoding and file writes are outside the measured interval. These times do not measure presentation cadence.
- Compare `measured.comparison.trials` in nanoseconds and `measured.timings` in microseconds at the same level. Each level compares 99,532,800 RGB and ID samples against fresh full-detail Metal draws. Read maximum changed and lost pixels, defect pose, covered pixels and triangle counts. Levels 0 and 1 must be exact. Levels 2 and 3 must show visible defects. The app reloads the chosen setting, restores full detail and requires all 24 pairs of raw frames to match. The CPU probe checks depth separately.
- Read the CPU model, logical processor count, kernel, [GPU name](https://developer.apple.com/documentation/metal/mtldevice/name), peak process RSS and the largest observed [currentAllocatedSize](https://developer.apple.com/documentation/metal/mtldevice/currentallocatedsize) after each draw. The latter is a device resource counter. Keep it separate from RSS. The existing Cocoa binding uses `objc_msgSend` and `sel_registerName` for `name`, `length`, `characterAtIndex:` and `currentAllocatedSize`. The package manifests list the required selectors.
- **Ridge Darwin arm64 metal** requires matching CPU and GPU names of Apple M5, valid command timestamps and memory counters. The p95 frame and command budgets are 16,666,666 ns and the process RSS cap is 512 MiB. A missed budget fails the row. A different chip, missing timing evidence or no launch leaves it skipped. The CPU and device reports each mark other backends as skipped. Read both separately.

## Measured on Apple M5

Both releases came from [15042da](https://github.com/notakshayp/rakt/commit/15042daba3175eed0b0c52ab0812a9dd13ae40f5) using Blood 0.0.19 on Darwin arm64 27.2.0, with ten logical processors. The standalone commands above ran the 320 × 180 game and the signed 1920 × 1080 Metal app separately. The two reports share the edited project and route hashes. They each selected level 1 and matched all 24 restored full-detail views. The [Linux run](https://github.com/notakshayp/rakt/actions/runs/51543931028/job/159299305900) tested its own CPU target and skipped both Mac targets.

| Measurement | [CPU report](evidence/ridge/cpu-evidence.json) | [Metal report](evidence/ridge/metal.json) |
| --- | ---: | ---: |
| Full-detail frame p95 | 2.572 ms | 7.842 ms |
| Retained frame p50 / p95 / p99 | 1.739 / 1.995 / 2.119 ms | 1.939 / 3.656 / 3.939 ms |
| GPU command p95, full → retained | — | 4.353 → 2.666 ms |
| Process peak RSS | 13,762,560 B | 89,833,472 B |
| Largest observed device allocation at level 1 | — | 21,200,896 B |
| Changed / compared pixels at level 1 | 0 / 2,764,800 | 0 / 99,532,800 |
| Changed pixels at levels 2 / 3 | 82,058 / 120,694 | 2,880,864 / 4,279,012 |

Each column compares against its own full-detail rendering. All 192 device timings were available. On Metal, level 1 raised the median command time from 472 to 731 µs while reducing the p95. The results cover this capture route and exclude presentation. A later combined run failed to obtain a CPU report. A subprocess test reproduced a host probe failure at the original ten-second deadline, before any rendering. The bounded retry above addresses that failure independently of the recorded numbers.

| View | Before | Edited, retained level |
| --- | --- | --- |
| First flight · Metal | ![Valley with trees](evidence/ridge/metal-before-5.png) | ![Cleared ridge](evidence/ridge/metal-after-5.png) |
| Crossing flight · Metal | ![Crossing over the original trees](evidence/ridge/metal-before-17.png) | ![Crossing over the new hill](evidence/ridge/metal-after-17.png) |
| First flight · CPU | ![Original CPU valley](evidence/ridge/cpu-before-5.png) | ![Edited CPU valley](evidence/ridge/cpu-after-5.png) |
| Crossing flight · CPU | ![Original CPU tree line](evidence/ridge/cpu-before-17.png) | ![Raised CPU clearing](evidence/ridge/cpu-after-17.png) |

The original 7,478 trees fell to 7,388 after clearing and 7,317 after raising the ground. The [indexed stream](evidence/ridge/cpu-geometry.json) submitted 818,080 triangles per lap at the retained setting. The [saved choice](evidence/ridge/cpu-selection.json) and [fresh-process replay](evidence/ridge/cpu-replay.json) show the return to level 0. On both backends, [W](evidence/ridge/cpu-miss.json) stopped at (−500, −750) with a [miss](evidence/ridge/metal-miss.png), and [WWDDWW](evidence/ridge/cpu-hit.json) reached the [marker](evidence/ridge/metal-flight.png) at (0, 0). The root tests check the saved reports with the same predicates used for live trials. They do not change the current machine's outcomes.
