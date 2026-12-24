# Alpine Scans

**Experimental.** This is a separate workload from the Alpine Pass in the shared benchmark. It has its own scene resolution, downloaded assets, control mode and sample counts, so do not compare the two sets of numbers. Use `blood run rakt.bench` and the common guide, `docs/benchmarks.md`, for project results. Both shipped in [PR #18](https://github.com/notakshayp/rakt/pull/18). This scene is not part of that suite.

A drone makes one unbroken 90-second flight. It starts high over a mountain lake in the early afternoon, dives to the water and spends most of the trip under a fir forest. The light drifts to sunset, then night, and the drone's lamp takes over. It crosses the lake again and climbs above the valley. [Alpine Scans](../examples/consumer/alpine_scans/main.blood) is a separate Blood package. Trees, stones, ground plants, hillsides and their lake reflections all pick meshes with [`select_detail`](detail.md).

| Overlook | Forest by day |
| --- | --- |
| ![The lake and forest from above](reference/alpine-scans-adaptive-0.jpg) | ![Fir trunks on uneven ground](reference/alpine-scans-adaptive-1.jpg) |

| Every visible mesh at full detail | Same pose and hour, adaptive |
| --- | --- |
| ![The forest at full detail](reference/alpine-scans-full-2.jpg) | ![The same forest with adaptive meshes](reference/alpine-scans-adaptive-2.jpg) |

These are 1920 × 1080 GPU captures reduced to 1600 pixels and re-encoded as JPEG. [Capture report](evidence/alpine-scans-captures.json) · [Timing report](evidence/alpine-scans-bench.json) · [Asset list](evidence/alpine-scans-assets.json)

## M5 pixel budget experiment

The [engine raster helper](../engine/raster.blood) finds the largest integral resolution that preserves the exact aspect ratio under a pixel count and a device side limit. It uses integer division to prevent overflow. An impossible budget returns `None`. Both camera selection and the actual render pass use the resulting extent. A game can request a different budget for each view. No platform-specific classes enter the calculation.

After the [normal build](#reproduce), run the following modes one at a time. The 720 modes keep the same 1920 × 1080 output and 1280 × 720 reflection. The original `play` defaults and the 2240 × 1260 film settings are unchanged.

```sh
./AlpineScans.app/Contents/MacOS/alpine_scans bench720
./AlpineScans.app/Contents/MacOS/alpine_scans bench
./AlpineScans.app/Contents/MacOS/alpine_scans smoke720
./AlpineScans.app/Contents/MacOS/alpine_scans play720
```

Revision [04ffa12](https://github.com/notakshayp/rakt/commit/04ffa120935acff478cb2aadc5e486f9e5d5533f), 16 GB Apple M5 MacBook Air on AC, macOS 27.2.1, Metal. One app build with a different default task per launch. The 720p run preceded the higher-resolution run. Each measured fixed, adaptive, adaptive, fixed across the same four stretches. Each row below contains 120 adaptive frames after ten warmup frames per stretch. Percentiles use nearest rank. The 30 Hz and 60 Hz columns count CPU plus GPU wall times exceeding a period, measured before rounding. No GPU samples were missing.

| Main scene | Whole frame p50 / p95 / p99, ms | GPU p95, ms | Over 30 Hz budget | Over 60 Hz budget | Mean main triangles |
|---|---|---:|---:|---:|---:|
| [1280 × 720](evidence/alpine-scans-720.json) A | 18.15 / 22.97 / 25.26 | 21.62 | 0 | 90 | 6,781,733 |
| 1280 × 720 B | 18.28 / 23.31 / 25.50 | 21.95 | 0 | 88 | 6,781,733 |
| [2240 × 1260](evidence/alpine-scans-1260.json) A | 30.44 / 37.98 / 39.40 | 36.75 | 38 | 120 | 8,990,230 |
| 2240 × 1260 B | 31.32 / 38.86 / 39.93 | 37.76 | 44 | 120 | 8,990,230 |

The lower pixel budget also selects coarser meshes. Mirror triangles stayed at 5,422,543 in all four adaptive trials. Expect less fine detail at 720p. This experiment cannot isolate pixel shading from geometry. The fixed mode still exceeded 33.33 ms on every measured frame at both resolutions. A small render target alone did not solve the geometry bottleneck.

A separate 180-frame windowed `smoke720` launch returned `{"ok":true,"task":"smoke720"}`. It checks startup, presentation and clean exit. These offscreen timings cannot establish displayed frame pacing or sustained power behavior. [#76](https://github.com/notakshayp/rakt/issues/76) still needs repeated reversed resolution order, cold costs, a 20-minute presented run, working set and thermal measurements. Keep the [shared suite](benchmarks.md) separate from this external scene.

## Full flight at f1f28ce

The M5 produced 2,700 PNGs at 1920 × 1080 in about 452 seconds between first and last file creation. The 30 fps shot clock sets playback speed. A separate cold launch of `clip 730 739` reproduced all nine corresponding film PNGs byte for byte. This checks one seek in a procedural scene. It leaves dynamic histories, other hardware and perceptual motion review as separate checks. [Export manifest](evidence/alpine-flight.json)

Each pair shows the previous flight on the left and the new flight on the right. Compare the shoreline profile and distant tree line, the planted roots, the illuminated bank and the disturbed reflection. The changed relief also changes where some plants can grow.

| 15.00 s · lake descent | 24.57 s · entering the firs |
|---|---|
| [![Lake descent](reference/flight-450.jpg)](reference/flight-450.jpg) | [![Forest](reference/flight-737.jpg)](reference/flight-737.jpg) |
| 58.83 s · dusk shoreline | 77.00 s · night pass |
| [![Shore](reference/flight-1765.jpg)](reference/flight-1765.jpg) | [![Wake](reference/flight-2310.jpg)](reference/flight-2310.jpg) |

[Combined benchmark](evidence/alpine-flight-bench.json) ran after the full export. The two offscreen adaptive trials at the live detail setting gave whole-frame medians of 41.00 and 38.83 ms, p95 of 54.59 and 51.69 ms, and GPU medians of 37.86 and 34.66 ms. No GPU samples were missing. This misses 33.33 ms at this resolution. The fixed trials had p95 of 137.17 and 134.60 ms. The earlier terrain-only trials and this post-export session differ in load and conditions. Do not assign the difference to an individual shader. Peak process memory and displayed input latency were unavailable. The live 720p sustained test is tracked in [#76](https://github.com/notakshayp/rakt/issues/76).

## Controls

| Action | Control |
| --- | --- |
| Switch fixed and adaptive detail | **L** |
| Leave or rejoin the drone route | **P** |
| Fly | **W A S D**, **E** up, **Q** down |
| Look | **Left-drag** or **arrow keys** |
| Advance one hour, hold the clock | **T**, **Y** |
| Restart, quit | **R**, **Esc** |

The route carries its own day. In free flight a day lasts four minutes. The title shows the clock, triangle and tier counts and GPU time.

## Measured comparison

This table and the stills above predate the fixed ground described [below](#ground-that-stays-put). That section has its own before and after timings.

Apple M5, 1920 × 1080 output resolved from a 2240 × 1260 scene. Each trial covers four 30-frame stretches of the route after 10 warm frames each, 120 measured frames in all. Trials ran fixed, adaptive, adaptive, fixed. Frames render offscreen with no window.

| Measure | Fixed 1 | Adaptive 1 | Adaptive 2 | Fixed 2 |
| --- | ---: | ---: | ---: | ---: |
| Main view triangles, mean | 37.3 M | 8.7 M | 8.7 M | 37.3 M |
| Mirror triangles, mean | 37.9 M | 5.5 M | 5.5 M | 37.9 M |
| Shadow triangles, mean | 3.2 M | 3.2 M | 3.2 M | 3.2 M |
| GPU time, median | 72.1 ms | 34.0 ms | 29.4 ms | 65.7 ms |
| GPU time, p95 | 107.9 ms | 48.3 ms | 47.1 ms | 102.4 ms |
| Whole frame, median | 72.7 ms | 36.5 ms | 32.4 ms | 66.8 ms |
| Whole frame, p95 | 109.1 ms | 49.6 ms | 48.2 ms | 102.8 ms |
| Selection for both views, median | 0.56 ms | 0.58 ms | 0.60 ms | 0.58 ms |
| Building lists, median | 2.01 ms | 2.05 ms | 2.04 ms | 2.12 ms |
| Uploads, median | 1.97 ms | 1.74 ms | 1.48 ms | 1.64 ms |
| Frames that updated meshes | 16 / 120 | 16 / 120 | 16 / 120 | 16 / 120 |

**Fixed** draws the finest hillside mesh and the middle mesh of every visible object. It is the control because true full detail is impractical. In the paired stills, full detail submitted 0.63 to 1.19 billion main-view triangles and took 0.9 to 2.0 seconds of GPU time per frame.

- Adaptive meshes cut median GPU time by about 2 to 2.5 times and main-view triangles by 4.3 times. Shading, water, sky, shadows and the close ground grid do not shrink with the meshes.
- **Adaptive frames took a median of 32 to 36 ms, about 30 frames per second.** The p95 was 48 to 50 ms. An earlier build without the dense grass took about 24 ms.
- The two orders differ by up to 16% in GPU time. Other desktop work may have contributed. These are completion times, not display FPS.

## What the detail system drives

| Part | Detail | How the choice reaches the GPU |
| --- | --- | --- |
| Ground within 256 m | Three nested grids with 0.4, 0.8 and 1.6 m cells | One fixed index list. The shader places the vertices with [`ring_vertex`](../engine/ground_rings.blood) arithmetic. |
| 256 hillside chunks | One 5 m mesh, culled per view | The index stream changes through `upload_mesh`. |
| Trees, shrubs, stones, grass, ferns and logs | Three meshes for each of 14 models. The coarse fir is a card. | Instance ID lists per model and level. |
| The lake's mirror | The same meshes | A reflected projection with its own histories and lists |

Selection uses a guard projection. It widens the view by a third in each direction at the same pixels per metre, so objects are ready before they enter the frame. It runs after three metres of travel or 0.05 radians of turn or bank.

## Ground that stays put

The first film had ground that swelled near the drone and trees that filled in late. Four causes were found in its frames and shaders.

| What the film showed | Cause | Now |
| --- | --- | --- |
| Ground rises ahead of the drone | Bumps were scaled by distance from the camera, 46 to 60 m out | [`ReliefTile`](../engine/ground_rings.blood) bumps are part of the world. Distance only changes how finely they are sampled. |
| Trees, stones and the lake bed drift | Each added the same camera-scaled offset | They are planted once on `Land.surface`. The shader reads the same data. |
| Bare trees turn bushy on approach | The far mesh kept 1 in 38 sprays and swapped on a 0.8 s timer | Cards photographed from the middle mesh keep its crown. [`detail_mix`](../engine/detail.blood) blends by size alone, over 20% either side of each boundary. |
| Shadows change ahead of the drone | Shadow meshes depended on distance from a moving centre | One shadow shape per model |

At startup each of the three firs is photographed from 16 sides and five heights. A distant fir is two triangles that blend the nearest views. Shadow cards have fixed gaps so light still reaches the forest floor.

[The standalone ground example](../examples/consumer/ground/main.blood) flies past 48 fixed places and counts only height changes. The old approach moved ground by up to 1.08 pixels in a frame and 16.8 pixels in total. The rings move it by up to 0.26 and 5.1.

```sh
blood test ground
blood build ground.main -o ground-run && ./ground-run
```

To look for pops in the valley, two stretches were rendered in steps of a tenth of a frame. A pop would stand out because real motion almost vanishes. The largest change between images was 1.08 times the median in the forest (90 images) and 1.05 times on the shore approach (80). Other stretches have not been checked this way.

| Adaptive, two trials each | Before | After |
| --- | ---: | ---: |
| Whole frame, median | 29.5, 32.3 ms | 30.3, 31.6 ms |
| GPU time, median | 28.8, 29.1 ms | 27.7, 30.2 ms |
| Whole frame, p95 | 38.5, 38.6 ms | 38.7, 39.2 ms |
| Selection, median | 0.59, 0.60 ms | 1.09, 1.22 ms |
| Main view triangles, mean | 8.7 M | 9.0 M |
| Shadow triangles, mean | 3.2 M | 1.6 M |

Both builds ran back to back on one Apple M5. [Raw results](evidence/alpine-scans-surface.json)

The [shot clock](../engine/shot.blood) maps index and subdivision directly to seconds and normalized route progress. `film`, `clip` and `views` use a fixed 1.35× multiplier for choosing and blending meshes in both views. The lens stays put. Live play and the timing run stay at 1×. Every output sample refreshes visibility. The reference pairs run only in `capture`.

`clip FROM TO` exports a half-open range from the 2,700-frame film. With a third argument of 10, indices count tenths of a frame. For example, `clip 7300 7390 10` writes 90 images starting at film frame 730. For ordinary range exports use `clip 730 739`. Inspect daylight, reflection and shadow alignment at the same indices. The flight is procedural, with no simulated history to pre-roll. General effects and exposure histories remain in [#66](https://github.com/notakshayp/rakt/issues/66).

## Ground, light and water

Layered noise shapes the hills, gullies and hollows. Finer knolls, hummocks and ruts repeat every 409.6 m and fade out at the shore. The rings have a fixed 512,000 triangles in every mode.

The clock moves the sun, moon, sky, haze, stars, exposure and clouds. Mountains shade the valley through a map marched from the height field every frame. Trees and stones within 340 m cast a second shadow map. After dark the drone carries a headlamp and alternating red and green wing lights. The lamp sits at the camera, so the shadows it would cast are hidden from view and are not drawn.

The lake samples a real mirrored render, refracts a pebble bed and absorbs red light first with depth. Small waves turn toward the shore and leave thin foam. The last centimetres of water fade to the wet stones below. This is not a fluid simulation, and reflections assume a flat lake.

## Assets

The ground, rock, snow, pebble, bark and sprig images, the needle geometry and the stone models come from [Poly Haven](https://polyhaven.com/license) under CC0. The [asset list](evidence/alpine-scans-assets.json) records all 39 URLs, sizes and MD5 sums. The files are not in this repository. Heights, placement, sky, water, grass and tree structure are generated by this package.

The scanned fir is an eight-metre sapling with about 71,000 needles, each modelled separately. [The packer](../examples/consumer/alpine_scans/scan.blood) grows firs about 27 m tall with tapered trunks and 104 branches. It covers them with folded sprays that use the scanned sprig photographs. The nearest tier adds needles copied from the scan. Stones are scans simplified on a grid.

## Reproduce

Use Apple Silicon macOS, Blood 0.0.19 on `PATH`, `curl`, `jq` and FFmpeg. Run from a clean checkout. The download is 168 MB.

```sh
set -e
mkdir -p out/assets out/consumer/kit/platform
jq -r '.files[].url' docs/evidence/alpine-scans-assets.json | (cd out/assets && xargs -n1 -P6 curl -sfO)
jq -r '.files[] | "\(.md5)  \(.url | split("/") | last)"' docs/evidence/alpine-scans-assets.json | (cd out/assets && md5sum -c -)
cd out/assets
raw() { ffmpeg -loglevel error -y "$@" -pix_fmt rgba -f rawvideo -; }
plain="rocky_terrain_02 aerial_grass_rock rock_face_03 forrest_ground_01 snow_02 ganges_river_pebbles"
raised="forest_ground_04 brown_mud_leaves_01 pine_bark"
{ for n in $(echo $plain); do raw -i ${n}_diff_2k.jpg -vf scale=2048:2048; done
  for n in $(echo $raised); do raw -i ${n}_diff_2k.jpg -i ${n}_disp_2k.jpg -filter_complex "[1]format=gray,scale=2048:2048[a];[0]scale=2048:2048[c];[c][a]alphamerge"; done; } > ground.rgba
for n in $(echo $plain $raised); do raw -i ${n}_nor_gl_2k.jpg -vf scale=2048:2048; done > ground-bumps.rgba
{ raw -i fir_sapling_medium_twigs_diff_2k.jpg -i fir_sapling_medium_twigs_alpha_2k.jpg -filter_complex "[1]format=gray[a];[0][a]alphamerge,scale=1024:1024"
  for n in fir_sapling_medium_branches_diff_2k rock_moss_set_01_diff_1k boulder_01_diff_1k namaqualand_boulder_02_diff_1k; do raw -i $n.jpg -vf scale=1024:1024; done; } > skin.rgba
{ raw -i fir_sapling_medium_twigs_nor_gl_2k.jpg -vf scale=1024:1024
  raw -f lavfi -i color=0x8080ff:s=1024x1024 -frames:v 1
  for n in rock_moss_set_01 boulder_01 namaqualand_boulder_02; do raw -i ${n}_nor_gl_1k.jpg -vf scale=1024:1024; done; } > skin-bumps.rgba
cd ../..
cp -R examples/consumer/ out/consumer/
cp -R LICENSE engine out/consumer/kit/
cp platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal out/consumer/kit/platform/
cd out/consumer
blood check
blood test
blood build alpine_scans.pack -o pack
./pack ../assets ../assets/scans.bin
app=AlpineScans.app/Contents
mkdir -p $app/MacOS $app/Resources
cp alpine_scans/Info.plist $app/
cp kit/engine/tiling.metal kit/engine/wash.metal alpine_scans/*.metal ../assets/*.rgba ../assets/scans.bin $app/Resources/
blood build alpine_scans.main -o $app/MacOS/alpine_scans
codesign --force --sign - AlpineScans.app
codesign --verify --strict AlpineScans.app
./$app/MacOS/alpine_scans capture
./$app/MacOS/alpine_scans bench
./$app/MacOS/alpine_scans play
```

The true full-detail stills submit over two billion triangles per frame and can stall other GPU work for a few seconds. `capture`, `views`, `bench` and `film` write to `out/consumer/alpine-scans-results` and exit. `views` saves twelve stills along the route. `smoke` shows 180 frames and exits. `play` stays open until **Esc**. Missing downloads report `missing_assets`. `film` renders 2,700 frames of the whole route, 90 seconds at 30 fps, with numbered PNGs and a JSON summary. `bench` opens no window. It samples four separate stretches of the route, so it is not a preview of the flight. Encode it with the command below.

```sh
ffmpeg -framerate 30 -i alpine-scans-results/film-%d.png -map_metadata -1 -c:v libx264 -pix_fmt yuv420p -crf 23 -movflags +faststart -an alpine-scans-results/alpine-scans.mp4
```

## Renderer gap for issue 17

**This example drives Metal directly.** The kit's indexed path draws one mesh with one shader and cannot bind textures, draw instances, render to a texture or cast shadows. [stage.blood](../examples/consumer/alpine_scans/stage.blood) therefore encodes its own passes. It reads the kit renderer's queue, pipeline, depth state, layer and terrain buffers but never releases them. Those fields are public, not a stable contract, so a renderer change can break this example.

[Issue #17](https://github.com/notakshayp/rakt/issues/17) should cover these missing kit features.

- Textures and texture arrays with mipmaps, bound to vertex and fragment stages.
- Instanced indexed draws.
- Several passes and materials per frame, with depth textures that later passes can sample. The water also reads the pixel below it through framebuffer fetch, which is specific to Apple GPUs.

Alpine Scans now calls `upload_mesh` once, then `upload_indices` as visibility changes. A new stage is required for replacement terrain.

The package adds three typed `objc_msgSend` calls: `drawPrimitives:vertexStart:vertexCount:instanceCount:`, `drawIndexedPrimitives:indexCount:indexType:indexBuffer:indexBufferOffset:instanceCount:` and `replaceRegion:mipmapLevel:slice:withBytes:bytesPerRow:bytesPerImage:`. Its [manifest](../examples/consumer/alpine_scans/package.blood) names every added selector. The shared platform files are unchanged.

## Limits

- In the first build, adaptive and full detail were easiest to tell apart from high above. Structural similarity was 0.69 at the overlook and 0.93 to 0.96 at the other three stills.
- Distant firs are flat cards. Views between two photographs mix both, which softens fine boughs.
- There is no occlusion culling. Trees behind a ridge are still drawn.
- Fine bumps in the ground flatten gradually between 35 and 256 m. The lake's mirror uses the 5 m ground throughout.
- Grass casts no sun shadow.
- Tested on one Apple M5. Other GPUs and long sessions are untested.

## Pebble mapping

[The kit sampler](../engine/tiling.metal) uses the same triangular chart on both banks and through the water. Each world-space lattice vertex selects a stable scale, rotation and offset. The three samples share their transform with the screen derivatives. Rotate the decoded tangent slope back into the chart before combining it with the surface. The scan has downward V. This assumes isotropic material without landmarks or directional features. It borrows the lattice idea from [procedural stochastic texturing](https://thomasdeliot.wixsite.com/blog/single-post/2018/10/08/procedural-stochastic-textures-by-tiling-and-blending-gpu-zen-2). It omits histogram transfer and uses fourth-power weights for contrast. Visible stones cost three taps per map. At strong minification the transition can briefly use four albedo taps before falling back to one.

A local M5 material probe used the actual layer 5 maps and the film resolve. To repeat, draw two flat full-width strips, 2240 × 630 each, with a 2.4 m period per 140 internal pixels, centred separately. Store linear luminance and remapped tangent X in R and G. In the first strip use the old scatter with pick noise at world × 0.071 + 3 and a single unrotated tangent sample. In the second use pebbleSample before tint. Resolve to 1920 × 1080, exclude 8 columns and 10 rows at each edge and compute horizontal Pearson correlation on overlapping pixels. No water or lighting was applied.

| Channel | 2.4 m (120 px) before → after | 4.8 m (240 px) before → after |
|---|---|---|
| Luminance | 0.5502 → −0.0075 | 0.4975 → −0.0140 |
| Tangent X | 1.0000 → 0.0046 | 1.0000 → 0.0046 |

Luminance standard deviation at 120 px went from 20.53 to 19.56 in resolved byte values. This tests specific repeats. Inspect moving refraction and the grazing-angle bank separately.

A signed capture bundle can set a default mode such as `views` in `Contents/Resources/task.txt` before signing. An explicit command-line mode takes precedence. Absence of the file launches play.

## Local airflow and lights

[Source timing and velocity](../engine/source.blood) take absolute seconds and metric positions. [The GPU field](../engine/wash.metal) models a short trail as a velocity-aligned segment, capped at twice the radius. Hover collapses it to a radial footprint. A smooth altitude cutoff and a finite radius bound its reach. It is an analytic surface effect with no fluid grid, persistent wakes, collision or extra render targets.

The consumer samples a symmetric difference on the flight curve, or the last simulation tick in free flight. Both views use the actual emitter, even for the reflected camera. Water slope and spray fade with depth, distance and pixel footprint. The water field ends at 7 m altitude and 9 m lateral distance. Flexible blades and bushes receive tip-weighted flow within 8 m. A steady beam fades out by 48 m, the two navigation lights by 15 m. Set `Moment.effects` to false for the matched control. This leaves the steady light in place.
