# Visibility for a camera, two reflections and a light

The [Prism demo](../examples/consumer/prism/visibility.blood) tests five objects against four views. Post 2 sits above the camera's top edge. Reusing the camera list would lose it in both reflections. The light also needs caster 4 on the right.

| World-space bounds | Camera | Water at 0 m | Water at 1 m | Light |
| --- | --- | --- | --- | --- |
| 1 · Low buoy | Yes | Yes | No | Yes |
| 2 · High post | No | Yes | Yes | Yes |
| 3 · Submerged object | Yes | No | No | Yes |
| 4 · Offscreen caster | No | No | No | Yes |
| 5 · Near-plane crossing | Yes | No | No | Yes |

Run `blood run rakt.bench` from a clean checkout with Blood 0.0.19. Look for **Prism visibility** in the [portable report](benchmarks.md). For just the fixture, export the consumer package from the repository root.

```sh
set -e
stage=$(mktemp -d)
git archive HEAD examples/consumer | tar -xf - -C "$stage"
root="$stage/examples/consumer"
git archive HEAD LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal | tar -xf - -C "$root/kit"
cd "$root"
blood test
blood run prism.visibility
```

Expected output

```json
{"ok":true,"camera":[1,3,5],"reflection_y0":[1,2],"reflection_y1":[2],"light":[1,2,3,4,5],"reverse_winding":true}
```

## Build the lists

1. Supply a `rakt.spatial.Aabb` per instance with a stable ID and finite, ordered corners in world metres. Invalid bounds are skipped.
2. Construct each [frustum](../engine/visibility.blood) once with `rakt.spatial.projection_frustum(p)`. It takes the existing `Projection` including aspect, near plane, optional far limit and lens shifts. Invalid projections select nothing.
3. For each horizontal water surface use `rakt.spatial.reflection_frustum(p,water_y)`. Use the resulting lens basis for projection. The flag `reverse_winding` indicates a left-handed basis. Reverse the front-face convention once if face culling is enabled. The last plane keeps the original viewer's side of the water.
4. Optional world-space cuts use `view.planes.push(.{origin:point,normal:inward})`. Planes keep points at nonnegative signed distance. Build a light camera separately for perspective shadows.
5. Pass every view the complete set of bounds. `rakt.spatial.visible_ids(view,boxes.view_of())` returns a new list in input order. For a single instance use `rakt.spatial.intersects(view,box)`.

For each plane the test checks the corner furthest along the inward normal. A box is rejected if even this corner is outside. Contact and straddling boxes survive. Some objects near frustum corners may survive all planes without actually entering the frustum.

## Resident chunks

Run `blood run prism.chunks` in the exported consumer above. The [portable route](../examples/consumer/prism/chunks.blood) checks the same four lists, then tests 90 camera poses against the original bounds for the camera and two reflectors. The 270 queries select 384 draws. Geometry payloads total 2,640 bytes initially, zero during motion and 528 for one replacement.

1. Open an indexed renderer with a caller shader. Use `rakt.mac.upload_chunk(mut g,mesh,.None)` for each world-space indexed mesh. Keep the returned handle within that renderer's lifetime. Replacing with `.Some(handle)` preserves the handle and draw order. Failed updates leave the old buffers intact.
2. Use `resident_bounds` and `resident_stats` for bounds and geometry accounting. The peak counts live mesh payloads only. It excludes transient replacement buffers, textures, uniforms and driver overhead. The bounds ID is the handle serial. Shaders still receive the game’s vertex IDs.
3. Pass a `rakt.spatial.ChunkView` with the target-sized lens to `capture_chunks` or `present_chunks`. Use a different light lens for shadows and set `water_y` for each reflected view. Each call returns the submitted handles and index counts. Capture also returns PNG bytes. Presentation needs an attached layer. Both wait for completion.
4. Use `remove_chunk` to retire one handle. A reused slot receives a new serial. Call `shutdown` to free all remaining buffers.

The [example shader](../examples/consumer/prism/chunks.metal) takes six float4 values at vertex slot 1. The first four contain the eye, side, up and forward vectors with time, focal length, winding sign and near distance in their last lanes. The fifth gives the two lens shifts, horizontal half extent and far distance (zero disables it). The sixth supplies water height and clip sign. The reflected basis is already applied. The shader clips intersecting triangles. This example draws both faces.

Run `blood run rakt.bench -- --metal` on an Apple Silicon desktop. The [offscreen test](../examples/consumer/prism/chunks_gpu.blood) compares the selected and unculled draws for five poses, four views and two outputs (object ID and quantized reverse depth). It checks two target sizes, stale handles, rejected replacement, restoration and clipping against a physically trimmed post. Removing everything outside the camera must change three views. The live comparison below uses the same engine selection and upload APIs.

## Four-view presentation

[Compare the camera-only list on the left with independent lists on the right](evidence/sheet.mp4). The upper left tile shows the direct camera, the upper right reflects across 0 m, the lower left across 1 m and the lower right follows a moving light. Look for the orange post in both reflections and the pink caster in the light. The cyan platform lies below the upper plane. Purple geometry crosses the camera near plane. The left image loses objects that remain visible in other views.

| Camera list everywhere | Independent lists, identical to full draws |
| --- | --- |
| ![Two missing reflections and a missing caster](evidence/sheet-camera.png) | ![The orange post reflects at two different elevations](evidence/sheet-selected.png) |

Use the [standalone client](../examples/consumer/prism/sheet.blood) with the [caller shader](../examples/consumer/prism/sheet.metal). From the exported consumer at the top of this page run the following on a Mac desktop. Keep the window visible. The live checks request the foreground once at startup. A covered or inactive display can leave the presented time unavailable.

```sh
mkdir -p Views.app/Contents/{MacOS,Resources}
cp prism/Info.plist Views.app/Contents/
cp prism/sheet.metal Views.app/Contents/Resources/
echo full > Views.app/Contents/Resources/sheet-check.txt
blood build prism.main -o Views.app/Contents/MacOS/prism
codesign --force --sign - Views.app
codesign --verify --strict Views.app
open -n -W Views.app
cat prism-results/sheet.json
```

The public `rakt.spatial.chunk_sheet` takes four equally sized views. Leave its optional shared lens empty to select with each view. Supply a lens only to reproduce a shared-list error. Use `unculled` on each view for a full reference. The device entry `rakt.mac.draw_chunk_sheet` adds a seventh float4 to the chunk uniforms. Its first two components scale normalized device coordinates and the last two translate them. Clip against the original view boundaries as well as each water plane in the shader. All four tiles share one depth target and command. This diagnostic layout shows the separate pass outputs before material compositing.

Frame zero requests readback. Nonzero frame IDs present a live drawable and wait for command completion. Collect the oldest stamp with `collect_display` before reusing one of the two observation slots. A missing stamp stays unknown. The check requires at least 90% coverage. Set the marker to `short` and sign again for a smoke test with 45 measured frames per mode.

The [full run](evidence/sheet.json) on Apple M5 with Blood 0.0.19 compares 96 pairs of 640 × 360 ID and reverse-depth sheets at 48 poses before timing. The short clip uses the same poses, with flat colors and no readback during timed frames. Each 1280 × 720 live trial has 30 warm-up frames followed by 900 frames at a 30 Hz cap. The camera, two water heights and light follow the same path. Each trial replaces one 528-byte mesh twice. The camera and light move without any static geometry uploads.

| Mode | Camera / lower / raised / light draws | Vertex records | Indices | Displayed |
| --- | --- | ---: | ---: | ---: |
| Shared, visually wrong | 2069 / 2069 / 2069 / 2069 | 198,624 | 297,936 | 900 |
| All | 4500 / 4500 / 4500 / 4500 | 432,000 | 648,000 | 900 |
| Per view | 2069 / 1844 / 1084 / 4500 | 227,928 | 341,892 | 900 |

Each draw addresses 24 packed vertices with 36 indices. These are transform inputs. Hardware vertex invocations depend on cache reuse. Geometry peaked at 2,640 live bytes, per-view constants used 403,200 bytes per trial and the process high-water mark was 102,039,552 bytes including the image checks.

| p95 in µs | CPU build | Acquire | CPU completion wait | GPU | CPU total | Display interval | Camera sample to display |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Shared, visually wrong | 267 | 68 | 1,836 | 1,580 | 2,087 | 49,999 | 33,666 |
| All | 320 | 74 | 2,740 | 2,391 | 3,097 | 33,333 | 28,926 |
| Per view | 236 | 63 | 1,588 | 1,320 | 1,819 | 33,333 | 39,328 |

CPU build includes lens updates, replacements and encoding. CPU total spans the camera sample through synchronous submission and completion. It excludes pacing sleep, event handling and previous-frame observation. Camera sample time represents synthetic input. GPU duration overlaps the CPU wait. Percentiles cannot be added. The selected route reduced vertex inputs by 47.2% with the same p95 interval as the reference. Camera-to-display p95 rose by 10.4 ms. A single ordered trial on this small scene does not establish an interactive latency win.

## Occlusion after the opaque pass

A camera can see the bounds of a tree even when a ridge hides every pixel. Use [occlusion](../engine/occlusion.blood) to skip such trees in a second draw. The game chooses the opaque occluders. Build a fresh depth image for each camera, reflection or perspective light on every frame, including cuts. Supply bounds that enclose all animated vertices for that draw.

```blood
let report = rakt.spatial.occlusion(rakt.spatial.view_projection(f),f.depth.view_of(),boxes.view_of(),false)
for decision in report.decisions {
    if decision.reason is .Occluded { continue }
    // Submit the geometry for decision.id.
}
```

The input is one reciprocal camera-axis distance in metres⁻¹ per pixel, bottom row first. Zero means clear. Leave holes clear after alpha testing. Transparent layers cannot supply opaque depth. A Metal depth attachment with near/z values would need conversion and matching row orientation. Use this path only with matching projection, viewport, coverage and sample positions. Discard depth from previous frames.

The engine reduces 2×2 blocks to the minimum reciprocal depth, retaining odd edges. It projects all eight corners, pads the screen rectangle by a pixel and tests at most four covering blocks. The closest corner must be strictly behind all of them with a depth margin. A clear sample can keep additional geometry. Decisions preserve input order.

| Reason | What to do |
| --- | --- |
| Reference | The final argument was true. Submit all candidates without building the hierarchy. |
| Uncertain | Submit. Check lens, depth dimensions, bounds and upstream frustum filtering. |
| Near | Submit. At least one corner is at or behind the near plane. |
| Exposed | Submit. The hierarchy cannot prove complete coverage. |
| Occluded | Skip this object for this view and frame only. |

Run `blood run prism.ridge` in the isolated package above. The [route](../examples/consumer/prism/ridge.blood) submits 656 trees at 320 × 180. Twelve poses approach a split ridge and twelve more cross into the open, including a sudden turn and a cut back. The test compares every CPU depth, ID and color against drawing every tree. A visible tree through the gap at the first pose is required. Each half reports candidate, rejected and submitted counts, total CPU selection time (including the hierarchy), selected draw time and reference draw time in nanoseconds. Both draws exclude the shared ridge pass.

Run `blood run rakt.bench -- --metal` on an Apple Silicon desktop to check the same choices in [indexed Metal draws](../examples/consumer/prism/ridge_gpu.blood). The vertex buffer stays resident. A separate pass compares each object's ID and another compares reverse depth quantized to 24 bits. Each comparison is byte-exact against the full GPU draw. After two warmup draws the ID pass records 12 paired GPU command times per half in microseconds with alternating order. The report excludes CPU selection, index updates and readback from GPU times.

This is an opt-in CPU selector. An open view can cost more than drawing the original list. Measure the entire frame before enabling it in gameplay. The fixture exercises a CPU depth source and a specific Metal projection. It cannot establish equivalent coverage for arbitrary shaders or multisampling.

## Masked ridge views

If multiple batches share this frame's opaque depth, reduce it once. Assign separate view IDs to the camera, each mirror and each light. Advance the epoch every frame and whenever the opaque geometry, cutout mask or coverage changes. The hierarchy owns a reduced snapshot, so the source buffer can be reused.

```blood
let view = rakt.spatial.OcclusionView {epoch:frame,view_id:pass,lens:rakt.spatial.view_projection(f)}
let h = rakt.spatial.occlusion_hierarchy(view,f.depth.view_of())
let trees = rakt.spatial.occlusion_batch(h,view,tree_bounds.view_of(),false)
let rocks = rakt.spatial.occlusion_batch(h,view,rock_bounds.view_of(),false)
```

Pass the **current** view to every query. A different epoch, view ID, projection or invalid depth shape makes `occlusion_matches(h,view)` false. The query keeps every candidate as `uncertain`. The game must change the epoch when the scene changes at a fixed lens. The selector cannot detect stale input relabeled as current. Set the last argument to true for a full reference. Use `occlusion_reason(decision.reason)` to log why an instance survived.

Run these commands in the exported consumer at the top of this page. The three arguments to `ridge_inspect` are frame (0–23), view (0 camera, 1 mirror, 2 light) and tree ID (3–658). Invalid queries exit 2.

```sh
blood run prism.ridge_views
blood run prism.ridge_inspect -- 0 0 8
blood run prism.ridge_inspect -- 0 2 8
blood run prism.ridge_inspect -- 18 0 8
```

```jsonl
{"ok":true,"frame":0,"view":0,"id":8,"reason":"occluded","candidates":656,"submitted":402,"rejected":254}
{"ok":true,"frame":0,"view":2,"id":8,"reason":"exposed","candidates":656,"submitted":571,"rejected":85}
{"ok":true,"frame":18,"view":0,"id":8,"reason":"near","candidates":656,"submitted":656,"rejected":0}
```

The [second route](../examples/consumer/prism/ridge_views.blood) raises the grove four metres behind a masked sheet. It uses a nearest-sampled 32 × 32 opacity map with three holes. The camera crosses the sheet between frames 11 and 12, turns 180° at 18 and returns via an oblique view at 19. Each pose also has a reflection across the water at zero metres and a moving perspective light.

The [CPU run](evidence/bank-cpu.json) matched every ID, depth and color in all 72 views. It rejected 2,998 camera, 1,160 mirror and 1,942 light submissions, leaving 41,132 of 47,232 candidates. Queries with an incorrect epoch or view kept all 47,232. Reusing the previous frame's list directly would lose 16,221 visible tree pixels. Sealing holes in the depth source would lose 42,155. Reusing the camera list would lose 25,179 reflected pixels and 694 light-view pixels.

### Live draw comparison

Run `blood run rakt.bench -- --metal` at the repository root on an Apple Silicon desktop. To run only [the bank comparison](../examples/consumer/prism/ridge_views_gpu.blood), use the exported consumer.

```sh
mkdir -p BankCheck.app/Contents/MacOS BankCheck.app/Contents/Resources
cp prism/Info.plist BankCheck.app/Contents/
cp prism/bank.metal BankCheck.app/Contents/Resources/
echo yes > BankCheck.app/Contents/Resources/bank-check.txt
blood build prism.main -o BankCheck.app/Contents/MacOS/prism
codesign --force --sign - BankCheck.app
codesign --verify --strict BankCheck.app
open -n -W BankCheck.app
cat prism-results/bank.json
```

The [Metal run](evidence/bank-metal.json) compared 144 pairs of images across the same 72 views. Object IDs and 24-bit reverse depth matched full draws byte for byte. Reusing camera decisions changed seven mirror and four light ID images. Below, the same [shader](../examples/consumer/prism/bank.metal) renders both images. Only the depth used for selection in frame 0 changes.

| Masked depth preserves the grove | Solid depth wrongly removes it |
| --- | --- |
| ![Green trees visible through three openings](evidence/bank-camera.png) | ![Tree pixels disappear from the openings](evidence/bank-sealed.png) |

The timing run uses a 320 × 180 window drawable with display sync disabled, six warmup draws and twelve alternating full and selected pairs per half. Both start with resident vertices and a full index buffer. The selected path rasterizes masked depth on the CPU, reduces it, checks all 656 bounds and builds and uploads indices when needed. The blocked half transferred 1,404,000 index bytes. The open half rejected nothing and transferred zero.

Elapsed times include drawable acquisition and synchronous command completion. They exclude restoring the full list before each trial, window events, diagnostic captures, readback, encoding image files and the later display scanout. GPU times cover the command alone. The table gives arithmetic means in milliseconds on macOS 27.2.1 arm64 with Blood 0.0.19.

| Segment | CPU depth and selection | Index work | Full GPU | Selected GPU | Full elapsed | Selected elapsed |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Blocked | 1.290 | 0.225 | 3.587 | 2.947 | 12.007 | 10.842 |
| Open | 0.256 | No upload | 3.433 | 2.362 | 10.049 | 10.442 |

In the blocked segment, mean CPU selection and index work took 1.515 ms, exceeding the 0.641 ms difference in mean GPU time. The median elapsed time rose from 7.061 to 7.938 ms despite a lower mean. Drawable waits vary even in the open segment where both paths draw identical geometry. These short samples support keeping selection opt-in. Measure on the target scene before assuming an improvement. The comparison uses single-sample cutout coverage at mip level zero and separate mirror and light passes.
