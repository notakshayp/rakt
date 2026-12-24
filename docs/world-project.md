# Ridge · a packaged 64 km² world

A survey pilot must find a clearing on a newly raised ridge. [Ridge](../examples/consumer/yard/ridge.blood) supplies the flight plan and controls. The [world API](../engine/world_project.blood) builds a watershed, places trees and draws through the shared spatial renderer. [Tuning](../engine/world_project_tuning.blood) runs the same poses at every permitted detail level. The standalone package depends only on the exported Rakt SDK.

## Build and play

Use Blood 0.0.19 on Linux x86-64 with `lscpu`, or on Apple Silicon with `sysctl`. The benchmark uses the same release compiler and game entry. Use a new writable directory for each experiment. The game overwrites its own reports and images there.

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
./ridge tune
./ridge replay
./ridge W
./ridge WWDDWW
```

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

Two crossing flights contribute 12 poses each. After one warmup per level, each pose is visited twice. The second lap reverses the order of the levels. Each candidate gets 48 measured draws covering view allocation, visibility, geometry and rasterization. Reference draws, comparisons, PNG encoding, setup and disk access are outside those times. Reported p50, p95 and p99 use nearest ranks. With 48 frames the p99 equals the maximum. RSS is the process high-water mark after tuning, including both worlds and the comparison buffers.

A pixel changes if any of color, object ID or depth differs from the unculled edited world. A lost pixel has become background. Each candidate compares 2,764,800 pixels. The fastest accepted p95 wins, with lower levels winning ties. The checked-in limits require zero changed pixels. Both thinning levels must show visible defects. At poses 5 and 17, `before-*.png` shows the original terrain, `full-*.png` the edited full-detail view, and `after-*.png` the retained view. Both edits must change the image. The retained and edited full-detail files must match byte for byte.

The `comparison.outcomes` list follows `targets` in order. Missing observations, different processors, platforms, backends and resolutions produce `skipped`. Exceeding either budget produces `missed`. Only observed values inside both budgets produce `met`. A CPU result gives no Metal, display cadence or interactive window performance result. Timings vary with host load.
