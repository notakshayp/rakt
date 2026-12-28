# Recovering quality after a memory spike

The [Valley game](../examples/consumer/prism/valley.blood) renders a grove and a clearing, twice at each budget. The camera moves along the same path under fixed and adaptive settings. It casts a collision ray every tick against two world objects whose geometry stays constant. Only rendering consumes the quality settings.

## Run and inspect

Use Blood 0.0.19 and run `blood run rakt.bench` at the committed checkout. In the [exported consumer](../examples/consumer) use `blood run prism.valley_costs` to run only this comparison. The suite copies 32 PNGs into its revision directory. Compare `quality-60-fixed-18.png` with `quality-60-adaptive-18.png` for a loaded grove and the pair at tick 65 for the clearing. Frames 80–159 repeat the load pattern with continued movement. Each image samples one pixel per output cell on a common 320 × 180 grid. The test rejects an average absolute RGB error above 65 parts per thousand of channel range, rounded down, at any matched view.

The **Measured quality** row in `report.json` contains four runs in order, fixed and adaptive at 30 Hz, then fixed and adaptive at 60 Hz. Each includes 160 frame costs in microseconds. Timing covers CPU rasterization, the light view, shadow comparisons, geometry, leaves and effects. Simulation, PNG creation, diagnostic comparison and controller updates are outside the timer. This software renderer presents no frames to a display. Its GPU cost is null.

## Configure the controller

Construct a [controller](../engine/quality.blood) with authored shading and geometry tiers. Read `settings` before each draw. With a software backend, call `observe_software` afterwards using CPU and whole-frame time, the payload bytes in use and the projected allocation at the next higher tier. Passing GPU data here or forecasting fewer bytes than the current allocation fails. Use `observe` for an accelerated renderer, including frames with missing GPU telemetry. The existing [quality replay](benchmarks.md#adaptive-quality) exercises independent GPU and CPU pressure.

Valley allows 5,500,000 bytes of live render targets. RGB, ID and reciprocal depth occupy 16 bytes per pixel. The 640 × 360 camera and light view together need 7,372,800 bytes. In the clearing only the camera is needed. A lower tier uses 320 × 180, a smaller shadow pass and 40% of the effects. A second axis reduces decorative trees to 60% and raises the projected detail threshold. Reducing quality cannot change the collision query, as checked by a hash of all results and matching nonzero hit and miss counts.

The controller observes three frames of cooldown after a change and requires six consecutive frames of headroom before restoring. A cheap reduced frame cannot restore the expensive tier while that tier would still exceed the memory budget. The suite requires fewer over-budget allocations than the fixed case. `peak_target_bytes` includes the initial spike. `peak_rss` is the cumulative process high-water mark, including saved reference images. It cannot establish per-mode memory savings.

## CPU pressure at the geometry floor

When no cheaper geometry tier remains, sustained software CPU pressure can lower the shading level by one authored tier if a smaller raster is still available below it. A shadow or effects step at the same raster stays in the sequence. After a drop to a smaller raster, the controller scales the current CPU sample by the pixel ratio as a conservative estimate of the next higher raster's cost. Restoration still requires enough CPU and memory headroom for the configured number of frames.

In the [exported SDK](entities.md#play-and-inspect), run `blood run prism.software_pixel_route --release`. This test supplies costs to the real controller. The full raster has a 40 ms load during the first 24 frames. The 480 × 270 raster takes 20 ms in the same phase. The later light phase uses 8 ms at 480 × 270. The test expects three late frames, a downshift at tick 2, 21 heavy frames at the smaller raster and a return to 640 × 360 at tick 26. Geometry stays at its authored setting. Find the control under **Software pixel fallback** in the shared report. These input times are a workload model. The software rendering timings below come from actual Valley draws.

Use `blood run prism.software_pixel_ladder --release` in the same export to test three shading tiers. The first two use 640 × 360 with different shadow and effects budgets. The third uses 480 × 270. Compare the same fixture using the engine from [ab7bf0f](https://github.com/notakshayp/rakt/commit/ab7bf0f8017503b1b13298c065253f3728c57d00). Copy only `prism/quality.blood` into that baseline export before running the command.

| Native Linux run of the 32-frame load model | Baseline | With the ordered ladder |
| --- | ---: | ---: |
| Late frames | 24 | 8 |
| Heavy frames at 480 × 270 | 0 | 16 |
| Frames reported at the limit | 24 | 0 |
| Automatic shading levels selected | None | 1, 2, 1, 0 |
| Decision ticks | None | 2, 7, 26, 31 |

The baseline exits 1 because it stays at the first level. The fixed run exits 0. A second control offers only the two equal-resolution tiers and keeps reporting the floor during the 24 heavy frames on both revisions. The **Software shading ladder** row checks these decisions. Both controls use supplied frame costs.

## Observed timing

[Linux x86-64 at 4aee635](https://github.com/notakshayp/rakt/actions/runs/51533508230/job/159265216371) recorded these software costs. They vary with host load.

| Target | Fixed p95 | Adaptive p95 | Late frames, fixed / adaptive | Over budget, fixed / adaptive | Recovery in each clearing |
| --- | ---: | ---: | ---: | ---: | ---: |
| 30 Hz | 20.693 ms | 5.849 ms | 0 / 0 | 64 / 2 | 6 / 6 frames |
| 60 Hz | 20.896 ms | 5.840 ms | 64 / 2 | 64 / 2 | 6 / 6 frames |

`changes` lists decision ticks. `reversals` counts restoration in the heavy view or degradation in the light view. `recovery` counts light frames through the decision to restore resolution, effective on the following frame. `unrecovered` counts cycles ending at reduced resolution. A missed deadline, extra reversal or failed recovery remains visible even when the comparison itself passes.
