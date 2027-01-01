# Render your own game on Metal

[Prism](../examples/consumer/prism/main.blood) is a separate Blood package. It creates a Mac window, submits a crystal island, changes the geometry and camera, resizes the drawable, then orbits the uploaded island. The same [indexed draw](../platform/device.blood) runs the courtyard geometry passes. The export below deliberately leaves out the games, CLI and agent server.

| First camera | Raised crystal and second camera |
| --- | --- |
| ![Floating island, staircase on the right](evidence/prism-0.png) | ![A taller central crystal and stairs to the left](evidence/prism-1.png) |

[Orbit clip](https://github.com/notakshayp/rakt/raw/main/docs/evidence/orbit.mp4) · [Native result](evidence/prism.json) · [Game mesh](../examples/consumer/prism/art.blood) · [Shader](../examples/consumer/prism/prism.metal)

## Build without editing the engine

Use Apple Silicon macOS, the command line developer tools, Git and Blood 0.0.19. Start from a directory where a new clone can be created. If you already have the commit, start at the `rev` line from your checkout. The staging directory is independent and writable. The example is ad-hoc signed for local testing.

```sh
set -e
git clone https://github.com/notakshayp/rakt.git
cd rakt
rev=a55f76f12baeb31599f9cee95d454b832001230a
stage=$(mktemp -d)
git archive "$rev" examples/consumer | tar -xf - -C "$stage"
root="$stage/examples/consumer"
git archive "$rev" LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood | tar -xf - -C "$root/kit"
cd "$root"
blood check
blood test
mkdir -p Prism.app/Contents/MacOS Prism.app/Contents/Resources
cp prism/Info.plist Prism.app/Contents/
cp prism/prism.metal Prism.app/Contents/Resources/
blood build prism.main -o Prism.app/Contents/MacOS/prism
codesign --force --sign - Prism.app
codesign --verify --strict Prism.app
cd "$stage"
open -W "$root/Prism.app"
cat "$root/prism-results/report.json"
```

The [workspace](../examples/consumer/workspace.blood) pins the compiler. [Prism’s manifest](../examples/consumer/prism/package.blood) declares a local `.Path` dependency on the exported [kit](../examples/consumer/kit/package.blood) with native bindings enabled. The referenced revision supplies both the manifest and code. Export them together. The root project is an executable with a root-only toolchain setting. It cannot be used as an ordinary workspace member in this compiler. Blood uses fully qualified names such as `rakt.spatial.Indexed` and `rakt.mac.Renderer`.

For masked foliage, see the [geometry pass binding and sample](cutout.md#metal-geometry-pass). Use the current revision for both the SDK and the consumer when running this newer check.

## Check assets before opening Metal

For [#17](https://github.com/notakshayp/rakt/issues/17), run `blood run rakt.bench` from the checkout with Blood 0.0.19. To see the standalone consumer's response on Linux or macOS, export **this revision** from the repository root (the earlier pinned image example predates this API).

```sh
stage=$(mktemp -d)
git archive HEAD examples/consumer | tar -xf - -C "$stage"
root="$stage/examples/consumer"
git archive HEAD LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal | tar -xf - -C "$root/kit"
(cd "$root" && blood run prism.preflight)
```

[Prism](../examples/consumer/prism/preflight.blood) submits one `IndexedRequest` per asset to [`rakt.spatial.indexed_gaps`](../engine/indexed_contract.blood). The command succeeds when it prints the report. The sample deliberately requests unsupported features, so the report should contain `"ok":false`. The benchmark checks every ID and code in order.

| Asset | Expected gaps in order |
| --- | --- |
| 10 · 1280 × 720 with an 8 × 8 opacity mask | None |
| 20 · 4097 pixels wide with a 3 × 3 mask | `target_extent`, `opacity_side` |
| 30 · mapped material with shadows | `albedo_map`, `roughness_map`, `shadow_pass` |
| 40 · reflecting surface with a separate resolve | `planar_reflection`, `material_resolve` |

Use an empty gap list to proceed. Otherwise report each `asset_id` and `feature` and revise the import or explicitly select a fallback. Target dimensions must each be 1–4096 pixels. Omit `opacity_side` for an unmasked asset or request a power of two from 1 through 4096. Flags request engine bindings or passes on the public indexed path. A shader can still implement its own lighting math.

This portable check inspects declarations only. It cannot establish device availability, shader compilation, valid mesh bytes or a complete mip chain. Keep handling errors from the renderer.

## Render a scene with shadows and a reflection

Use the current export above. [Prism](../examples/consumer/prism/scene_gpu.blood) supplies five meshes, an opacity mask, a color atlas with roughness, a camera, a light and a horizontal lake. The [scene renderer](../platform/scene.blood) owns the intermediate textures, chooses draws from the resident chunks and resolves the final image.

| Original pose | Red gem moved 1.55 m right |
| --- | --- |
| ![Red reflection at lower left](evidence/prism-lake.png) | ![Red reflection closer to the centre](evidence/prism-lake-moved.png) |

Both captures use the same 640 × 360 camera at time zero. The red gem itself is above the frame. Moving its chunk changes the reflection and its shadow. The [Metal report](evidence/prism-lake.json) records four shadow draws, four mirror draws, three direct draws and one resolve. Each of the nine selected images matched the corresponding full draw byte for byte.

### Reproduce

In the exported consumer, run `blood run prism.scene_views`. The portable check uses the [five visibility boxes](visibility.md) and compares the ordered shadow, reflection and camera IDs. At 320 × 180 for all three views, the intermediate targets total 1,382,400 bytes. The test also rejects a budget one byte smaller.

On an Apple Silicon desktop, run `blood run rakt.bench -- --metal` from the repository root. For just the lake, use the exported consumer as follows.

```sh
cd "$root"
mkdir -p Scene.app/Contents/MacOS Scene.app/Contents/Resources
cp prism/Info.plist Scene.app/Contents/
cp kit/platform/scene.metal Scene.app/Contents/Resources/
echo live > Scene.app/Contents/Resources/scene-check.txt
blood build prism.main -o Scene.app/Contents/MacOS/prism
codesign --force --sign - Scene.app
codesign --verify --strict Scene.app
open -n -W Scene.app
cat prism-results/scene.json
```

Set the flag to `yes` before signing for offscreen checks only. The app writes both images beside the JSON. Expect nine pairs, a restored initial image and, in live mode, three successful presentations. The test changes the extent, restores it, moves one gem, varies roughness, switches the mask to opaque, turns the light away, moves the gem without shadows and restores the original inputs. It also verifies failure before materials exist, budget rejection, reused targets, live resize and shutdown.

### Use the public API

1. Call `rakt.spatial.scene_gaps` with your asset requests. This path supports the mapped inputs, shadow, planar reflection and resolve flags. Invalid sizes and conflicting mask extents name the offending asset. The earlier `indexed_gaps` describes the single-pass renderer. Use `scene_plan` to validate both lenses and the combined target budget on the CPU.
2. Supply the bundled [scene.metal](../platform/scene.metal) source to `rakt.mac.open_scene`. Use one renderer per scene. Defer `shutdown` even when setup fails. The consumer kit declares the resolve uniform binding `setFragmentBuffer:offset:atIndex:`. Games do not need Objective-C calls.
3. Call `upload_atlas`, `upload_opacity` and [upload_chunk](visibility.md#resident-chunks). Both textures must be bound even for solid materials. Use a white mask if all surfaces are opaque. Pass the same handle to replace a mesh. The game never binds the render targets.
4. Supply a `SceneViews` with `camera`, `light`, `water_y` and an optional `target_limit` in bytes. The default limit is 128 MiB. Use `unculled: true` for the reference. All three geometry lists and the reflected basis use the supplied projections. The mirror has the same size as the camera.
5. Use `capture_scene(mut g,views,seconds)` to get a PNG and report. For live output, call `scene_window` once, then `present_scene` with the same arguments. Presentation pumps the owned window and returns an empty PNG. Stop on `closed`. Both paths submit one command buffer and wait for completion.

Set `views.sky = rakt.atmosphere.scene_sky(air)` to use a frozen atmosphere in the scene resolve. Obtain `air` from `rakt.atmosphere.freeze` and use the same snapshot for other views. This drives the world-space sky, the water reflection fallback and display exposure. It adds four float4 values per lens and needs no new textures. Geometry still uses the scene's existing directional shading and supplied shadow lens. A missing sky uses the existing gradient and display curve.

Use [clustered scene lighting](scene-lighting.md) for the shared sun and ambient light on geometry, additional directional lights, local point and spot lights, stable sun cascades and a budgeted local shadow atlas. Prepare the camera and frozen atmosphere together before binding the frame.

The default shader reads the standard packed world vertices. In the high byte set bit `0x80` for mapped color, `0x40` for alpha testing and `0x20` for the reflector. All vertices of a triangle should agree on flags. Mapped vertices encode normalized atlas U and V in bits 8–15 and 0–7. The RGBA atlas stores RGB color and linear roughness in alpha. The separate R8 chain uses the same UVs with its uploaded cutoff in all three geometry passes. Unmapped vertices use RGB from the low 24 bits. The reflector should lie at `water_y` and is omitted from the mirror and shadow passes.

Use [per-material cutouts](cutout.md#per-material-scene-masks) when cards need independent textures, cutoffs or sampler addressing. The reserved high byte `0xd0` selects local UVs and the island's alpha channel. The legacy R8 slot stays bound for other materials. The `opacity_side` preflight field describes that shared R8 resource only.

For a custom material, prepend a Metal macro to the shader before opening the scene. The hook receives a float4 (linear color and roughness), a world position and the flag byte. For example, this tint preserves roughness.

```metal
#define RAKT_MATERIAL(m, p, flags) float4((m).rgb * float3(1.0, 0.85, 0.7), (m).a)
```

### Read the report

`draws` and `encode_ns` follow shadow, reflection, camera and resolve order. CPU encoding excludes selection, texture allocation, drawable acquisition, waiting and readback. Set `profile: true` to request whole-command `gpu_us`. Missing timestamps produce null. The live flag describes the test route. The two recorded reports come from captures before presentation.

`target_bytes` counts the three retained RGBA8 and Depth32Float pairs. `allocated_bytes` and `retired_bytes` describe changes on that call. Replacements are allocated before the old targets are released. The budget covers the resulting active set and excludes that temporary overlap, output, material textures, meshes and driver overhead. At 640 × 360 with a 512 × 512 light the target total was 5,783,552 bytes. At 320 × 180 it fell to 3,018,752 bytes. The light pair stayed resident and cumulative geometry uploads stayed at 29,696 bytes.

The scene has one perspective light and one horizontal reflector. Shadows affect the direct view. Roughness attenuates the reflected contribution. The renderer supports opaque and alpha-tested surfaces. It does not implement transparent blending or blurred reflections.

## Queue a multipass scene

[Quay](../examples/consumer/quay/main.blood) is a standalone game package. It uses the stock engine shader and has no native calls. [Its assets](../examples/consumer/quay/scene.blood) include water, a wall and two hanging panels with different alpha cutoffs, colors and sampler modes. Each frame has one command buffer. The engine plans the three views, performs alpha testing before writing depth, resolves shading, and either presents or returns a PNG. All paths share the same encoder.

### Bind independent maps

For imported glTF surfaces with tangent normals, metallic-roughness, ambient occlusion and emission, use the [streamed mapped draw path](mapped-scene.md). The color and roughness table below remains available for Quay and other existing chunks.

1. Build a `TextureAtlas` with role `.Color` in sRGB space and a separate `.Mask` atlas in linear space. Each color island has an optional alpha cutoff. Each roughness island has zero cutoff and stores roughness in red. The atlases may have different dimensions, layouts and mip counts.
2. Declare up to 64 [SceneMaterial](../engine/scene_material.blood) records. Set `albedo` and `roughness` to the corresponding island indices. The roughness coordinates are local UV times `scale` plus `offset` before wrapping. The transform components must be finite and at most 4096 in absolute value. Set `reflector` for surfaces on the water plane.
3. Run `rakt.spatial.scene_material_gaps(items.view_of(),color,rough)` before opening Metal. Each gap names the asset and missing feature. Use `scene_gaps` for general requirements, and `scene_plan` for the view and target budgets.
4. Call `rakt.mac.upload_scene_materials(mut g,items.view_of(),color,rough)`. This replaces both textures and the table together. The engine supplies a white shared mask if needed. The old bindings survive a failed upload. To switch back to `upload_atlas` or `queue_atlas`, retire or replace the referring chunks and call `remove_scene_materials`.
5. Use `rakt.spatial.scene_word(slot,tiles,u,v)` for each vertex. The material slot is its zero-based position in the list. The repeat count ranges from 1 to 4. Local UV endpoints use 0 and 255. The helper reserves high byte `0x98`. All three corners must use the same slot and repetition. The engine rejects mixed and unbound references before replacing a chunk. The material hook above receives the sampled color and roughness before shading.

### Submit and collect

Open a window with `scene_window` and use `queue_scene(mut g,views,seconds,id)` on the window thread. Use nonzero frame IDs unique among pending commands. The returned report describes submission. Wait for `collect_indexed(mut g,true)` to get the oldest frame ID, execution status and GPU duration. Pass false to poll. Check `pending_indexed(g)` and collect once before submitting a third frame. Use `shutdown_indexed` to wait for remaining frames and return their completions before releasing the renderer.

The renderer keeps up to two sets of light, mirror and camera targets. Each command retains its original geometry and material bindings through completion, so replacements and resize are allowed with a frame pending. A duplicate frame, full queue or budget failure is rejected before drawable acquisition. Drain pending work before switching to `present_scene` or `capture_scene`.

| Report field | Meaning |
| --- | --- |
| `backend`, `frame`, `pending`, `queued`, `presented` | Backend and submission state. Presentation means the draw requested presentation. |
| `frame_bytes`, `target_bytes` | Target bytes for this pose and all retained slots. The latter must fit `SceneViews.target_limit`. Blocking draws release any idle second set. |
| `geometry`, `materials` | Current geometry, typed-material revision and count, color, roughness, shared opacity and typed-table payload sizes. Excludes command-retained versions, the legacy island table and driver allocations. |
| `setup_ns`, `encode_ns`, `acquire_ns`, `submit_ns` | CPU setup including planning, four pass encodes, drawable acquisition and submission. Blocking submission includes the GPU wait. |
| `gpu_us` | Whole-command GPU time for profiled blocking draws. For queued draws use the completion with the matching ID. Zero in a completion means unavailable. |

For diagnostics, use `observe_scene(mut g,views,seconds,id,queued)` to retain a display receipt. Call `enable_display_copies` after installing the window and before resizing to include PNGs. After draining both commands, call `collect_display(mut g,true)` once per receipt. These copies check the submitted drawable pixels. A missing display timestamp cannot measure presentation latency. Leave copies disabled for normal rendering.

### Reproduce Quay

Run `blood run rakt.bench` from the repository root. The portable suite validates the [material plan](evidence/quay-plan.json) and compares the recorded PNGs in **Recorded Quay captures**. Add `-- --metal` for a fresh live comparison. To run Quay alone, first run the [current consumer export](#check-assets-before-opening-metal). An existing consumer can stay fixed while you export only the SDK from a new engine revision into a fresh kit.

```sh
cd "$root"
blood run quay.preflight
mkdir -p Quay.app/Contents/MacOS Quay.app/Contents/Resources
cp quay/Info.plist Quay.app/Contents/
cp kit/platform/scene.metal Quay.app/Contents/Resources/
echo yes > Quay.app/Contents/Resources/live.txt
blood build quay.main -o Quay.app/Contents/MacOS/quay
codesign --force --sign - Quay.app
codesign --verify --strict Quay.app
open -n -W Quay.app
cat quay-results/scene.json
```

The preflight injects a missing roughness island for asset 601, missing albedo for 602 and invalid roughness transform for 603. Panel counts are in shadow, mirror and camera order. The mirror-only pair has `[0,1,0]` and the shadow-only pair has `[1,0,0]`. Without `live.txt` the app runs the offscreen checks only. Mac CI builds and signs this package and runs the offscreen comparison when a Metal device is available.

#### Inspect typed slots

Run `blood run quay.material_ids --release` from the consumer export with Blood 0.0.19. The command rasterizes Quay's front panel, rear panel and water using the CPU inspection path. All occupied pixels in each view should report the intended typed slot. The material map stores `0x980000 + slot` for typed materials, independent of vertex UV and repeat count. Legacy faces keep the high byte of the packed word. Use the owner map to identify background pixels.

| Native Linux CPU inspection | Covered pixels | Before | With typed slot IDs |
| --- | ---: | ---: | ---: |
| Front panel | 5,184 | `0x98` | `0x980001` |
| Rear panel | 51,840 | `0x98` | `0x980002` |
| Water | 21,946 | `0x98` | `0x980000` |

For the before control, keep the Quay fixture and use the engine from [ab75144](https://github.com/notakshayp/rakt/commit/ab75144996bdb5b430288f245bd0ffd04244ba21) in the kit. That run exits 1 because it collapses all three IDs to 152. The updated command exits 0. The shared suite reports **Quay material IDs**. This check identifies packed selectors on the CPU for [#3](https://github.com/notakshayp/rakt/issues/3). The Metal checks below cover texture sampling, alpha coverage and lighting.

### M5 scene checks

An Apple M5 running macOS 27.2.1 and Blood 0.0.19 ran the signed Quay and Prism apps built from the standalone export before the branch rebase. The [scene implementation](https://github.com/notakshayp/rakt/commit/4a47c586aea408882038492b6c845096adeb64cd) and Quay source were unchanged by the rebase. The later four-view sheet check uses the separate indexed path.

The [Quay report](evidence/quay-results/scene.json) covers eight poses at alternating 400 × 400 and 256 × 256 with a 500 × 500 light. Every selected capture matched the unculled draw, the blocking drawable copy and the queued drawable copy byte for byte. For example, compare [capture 4](evidence/quay-results/capture-4.png), [blocking 4](evidence/quay-results/blocking-4.png) and [queued 4](evidence/quay-results/queued-4.png). The copies are taken before display composition.

| Panels visible in reflection only | Change panel color | Increase water roughness |
| --- | --- | --- |
| ![Striped and checked panels reflected in water](evidence/quay-results/queued-4.png) | ![Pink and gold reflection](evidence/quay-results/control-0.png) | ![Rough water with no panel reflection](evidence/quay-results/control-1.png) |

| Fill the reflected panels | Panels visible in shadow only | Fill the shadow casters |
| --- | --- | --- |
| ![Solid panels reflected in the water](evidence/quay-results/control-2.png) | ![Perforated shadow on the wall](evidence/quay-results/queued-6.png) | ![Opaque shadow on the same wall](evidence/quay-results/control-3.png) |

All four saved controls differed from their matching captures. The app also shifted the roughness UVs, checked that the image changed and confirmed that a rejected replacement preserved that image. Two queued poses retained 7,608,576 target bytes. Frames 13–18 reused both sets without allocation or retirement while changing the material and geometry buffers. Shutdown returned frames 31 and 32 in order after the game released its meshes and material references.

The table gives medians in microseconds over the eight diagnostic draws in each mode. The four pass columns measure CPU encoding. Blocking submission includes the wait. GPU duration covers the command including the diagnostic copy. The short run includes setup and resize and cannot establish a sustained frame rate.

| Mode | Shadow | Mirror | Camera | Resolve | Acquire | Submit | GPU |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Blocking | 16.33 | 8.27 | 5.88 | 14.21 | 7,129.83 | 994.67 | 740.5 |
| Queued | 15.44 | 11.44 | 8.00 | 15.75 | 12,900.67 | 8.67 | 195.0 |

With the same shader, [Prism's lake](evidence/quay-results/prism-scene.json) passed nine comparisons, three presentations and restoration. [The masked panels](evidence/quay-results/prism-panels.json) passed 64 comparisons covering 6,400,000 pixels and reused their geometry for all 120 camera moves. Both lake PNGs and all eight masked-panel PNGs matched the earlier [lake](#render-a-scene-with-shadows-and-a-reflection) and [panel](cutout.md#per-material-scene-masks) captures byte for byte.

## Integrate a scene

1. Keep your package and shader separate from the kit. From `main`, wire `provide { rakt.mac.Cocoa }`. Run window calls on the main thread. Use a pool per frame or event batch.
2. Read the shader relative to the executable in `Contents/MacOS`. Call `open_indexed` once. A missing shader reports `missing_shader`. When the process cannot get a device it reports `no_metal_device` and returns 1 before window setup. Errors in this example are also saved beside the app. Use a writable parent directory.
3. Create a game window or provide an existing NSView. Call `install` once. Prism starts at 960 × 540 points and later calls `window_size` for 800 × 450. Independently, `resize` sets drawable pixels to 960 × 540 and then 1280 × 720. Depth storage follows the actual target.
4. Call `upload_mesh` for new geometry. The application owns its byte arrays. RAKT copies them into Metal buffers. Invalid lengths and out-of-range indices are rejected before upload. Failed replacements retain the previous buffers.
5. Pass a camera and time in seconds to `present_indexed`. A camera change does not require a mesh upload. `poll_window` handles close and Escape. `capture_indexed` makes a separate diagnostic draw to a readable texture when requested. It is absent from live draws.
6. Treat the renderer as a single owner. Never copy or release its native handles yourself. Use `defer` for `close_window` and `shutdown`, including initialization failures. Shutdown removes the rendering view and releases native resources. Draw calls wait for command completion.

## GPU layout

| Data | Contract |
| --- | --- |
| Vertices, slot 0 | Little-endian 16-byte records. Three float32 coordinates in metres followed by a uint32 surface word. Prism packs a material byte and RGB as `0xIIRRGGBB`. |
| Index buffer | Little-endian uint32 triples. Each index addresses one vertex. Triangle order is preserved. |
| Camera, slot 1 | Four float4 records. XYZ holds eye, right, up and forward respectively. The fourth components hold seconds, focal length on a 320 × 180 reference image, zero and near distance in metres. |
| Shader functions | `drawWorld` and `recordSurface`. BGRA8Unorm, Depth32Float, clear depth 0 and greater comparison. Positive Z points forward. |

## Switch detail while keeping vertices on the GPU

For a scene with several index lists over one vertex table, call `upload_mesh` once. When the chosen triangles change, pass just their packed UInt32 triples to `rakt.mac.upload_indices(mut g, indices)`. Indices refer to the most recent successful full upload. Skip the call on unchanged frames. Use a new full upload when vertex positions, material words or the table order change.

Each successful change allocates one replacement Metal index buffer. Already encoded draws retain their old resources. An empty list, a partial triangle or an out-of-range index returns `invalid_indices` and leaves the previous draw intact. Skip submission if the whole scene is hidden. An error before the first mesh upload returns `mesh_not_ready` on an initialized renderer.

To reproduce the [offscreen check](../examples/consumer/prism/index_update.blood), export the current revision with `rev=$(git rev-parse HEAD)` in the build above. Before signing, run `echo yes > Prism.app/Contents/Resources/index-check.txt`. Launch the signed app and read `$root/prism-results/index-check.json`. The check renders the first Prism pose at 320 × 180, draws just the sky triangle, rejects an invalid update and restores the full island. The two sky PNGs must match byte for byte, as must the two island PNGs. The vertex buffer stays the same throughout.

```json
{"ok":true,"resident_vertices":true,"sky_only":true,"invalid_preserved":true,"restored":true}
```

## What was checked

Prism submitted 2,807 vertices and 2,873 triangles per pose. Both 960 × 540 diagnostic captures differed, while each matched its counterpart from a separate clean build on the same Mac. The report counts 240 additional live draws with the second mesh resident. That count is independent of display rate. CI builds and tests the isolated workspace and verifies the signed package. Native presentation needs a graphical Mac session.

To reproduce the four-second clip, add `echo yes > Prism.app/Contents/Resources/film.txt` before signing. After live presentation, this requests 120 additional fixed-step captures. From `$root` run the command below. The sample has no audio.

```sh
ffmpeg -hide_banner -loglevel error -y -framerate 30 -i prism-results/orbit-%d.png -c:v libx264 -threads 4 -crf 17 -pix_fmt yuv420p -movflags +faststart -an orbit.mp4
```

This initial interface supports one resident indexed mesh per renderer and a caller-supplied shader. For multiple materials, pass a material ID per vertex. Streaming scene chunks, skinned characters and a sustained live benchmark remain in [#3](https://github.com/notakshayp/rakt/issues/3).

## Two frames in flight (experimental)

The older pinned example above uses blocking draws. To try [#11](https://github.com/notakshayp/rakt/issues/11), use a checkout containing this section and substitute `rev=$(git rev-parse HEAD)` in the export. Record that SHA. Before signing, run the following in the staged workspace.

```sh
echo yes > Prism.app/Contents/Resources/queue.txt
```

After launch check `report.json` for success, then read `"$root/prism-results/queue.json"` from the same fresh export. Expect 240 ordered completions. The `timed` count excludes unavailable GPU timestamps. Prism first replaces the mesh and resizes with one uncollected submission, checks refusal of a third draw, drains both and compares a fresh blocking capture against the original second pose. This checks recovery of the blocking path. It does not compare displayed frames or measure presentation latency. Omit the marker for the original synchronous orbit.

- Call `queue_indexed(mut g,cam,seconds,id)` on the window thread with a nonzero ID unique among outstanding draws. Empty error means committed. Acquiring a drawable can still block. At two outstanding draws the call returns `queue_full` before drawable acquisition. Collect one before retrying.
- `pending_indexed(g)` counts uncollected submissions, including finished ones. Call `collect_indexed(mut g,false)` to poll the oldest or pass `true` to wait. ID zero with `pending` or `empty_queue` consumes nothing. A nonzero ID retires that draw, including on `command_failed`. Successful results include `gpu_us` (zero if unavailable).
- Each draw copies camera data. Uploads copy caller bytes into new buffers that the standard Metal command buffer retains for execution. Reuse caller storage after upload. Two alternating depth targets follow actual drawable sizes on reuse. During queued drawing, `g.main` is the next slot. Use a fresh autorelease pool per frame. The additional Objective-C selector is `retain` for the command buffer across pools, balanced by release at collection.
- Collect until empty before blocking presentation or capture. With outstanding work these return `frames_pending` or empty bytes respectively. Call `shutdown_indexed(mut g)` on the window thread before closing the window to wait, release the renderer and get a `ShutdownReport`. Its `first` and `second` fields hold uncollected results in submission order, including failures and GPU times. ID zero means an unused slot. The original `shutdown` still waits and discards the report.

The [resident chunk passes](visibility.md#resident-chunks) share the indexed depth targets. Collect all pending submissions before calling `capture_chunks` or `present_chunks`. Both return `.Err("frames_pending")` before allocating a capture texture or acquiring a drawable while either slot is occupied.

With the queue marker, Prism submits two extra draws after the orbit and any film capture. Each leaves its frame pool before shutdown. Check a fresh export for `report.json` with `ok=true` and `shutdown.json` with `{"ids":[241,242],"pending":0}` in `prism-results`. These probes are excluded from the 240 orbit draws. They test uncollected commands across pool boundaries. GPU execution may already have finished when shutdown starts.

Run `blood test -k 'indexed queue'` for deterministic queue state tests with simulated command status. A graphical Apple Silicon run is required to test the native lifetime and timing behavior.

## Measure the live frame queue

Use the current revision for **both** parts of the standalone build above. Include `platform/scene.blood` and `platform/scene.metal` in the kit export alongside `platform/cocoa.blood`, `platform/device.blood` and `platform/window.blood`. Before signing write `echo full > Prism.app/Contents/Resources/display-check.txt`. Allow just over two minutes for four live passes plus the diagnostic images. The shared desktop suite runs the same probe. For a smoke test only, replace `full` with `short` for 45 frames per pass.

The probe runs the same 1280 × 720 orbit, synchronized to the display and capped at 30 Hz. After 30 warm-up draws per run, the first two runs keep the mesh resident, blocking first and then queued. The last two runs switch meshes once a second and reverse the mode order. All 900 attempts in each run have frame IDs. The camera sample precedes the mesh update. Camera-to-display measures that software sample to Metal's display timestamp. A physical input device and panel response are outside this interval.

- `observe_indexed` takes a nonzero frame ID and either mode. Collect queued commands in order. The wait column measures the blocking wait in synchronous mode and the entire retirement call two ticks later in queued mode. These calls happen at different points in the frame. Acquisition is included in the presentation call.
- Release each observation with `collect_display`. The independent FIFO retains at most two drawables. Poll with `false` for a pending result or pass `true` at the sampling deadline to accept a missing stamp. The probe samples two ticks later, with a final 100 ms drain. A zero [presentedTime](https://developer.apple.com/documentation/metal/mtldrawable/presentedtime) is unavailable. Intervals never bridge that gap. The 30 Hz cap allows two ticks for observation. An exploratory 60 Hz run returned only two timestamps in 90 attempts.
- After measurement a fresh renderer enables `enable_display_copies` before resize. A blit copies each drawable in the same command as the draw. Prism drains the queue, then compares RGB bytes from both modes against an independent synchronous offscreen draw. The 24 poses include two sizes, changes of mesh while a command is pending, and a shutdown probe with IDs 100 and 101. The comparison checks submitted pixels, not the display compositor.
- Bindings added for observation are `CACurrentMediaTime`, `presentedTime`, `setFramebufferOnly:`, `framebufferOnly`, `blitCommandEncoder` and `copyFromTexture:toTexture:`. Ordinary calls do not retain drawables for measurement or issue copies.

Check `prism-results/report.json` for four runs and 24 matching triplets. The standalone app also saves `route-0.json` through `route-3.json` with individual attempts and separate PNGs for each mode. The shared suite requires at least 95% timestamp coverage for both GPU and presentation, validates mode order and checks shutdown. It does not require a performance gain.

### M5 queue measurements

[Probe revision e607046](https://github.com/notakshayp/rakt/commit/e6070462cabd3f4e031b5ea2fa39ef9dc04eb787) · macOS 27.2.1 · 16 GB Apple M5 MacBook Air · Blood 0.0.19 · [All timings in µs](evidence/prism-queue.json) · [Matched drawable samples](evidence/prism-queue.mp4)

Each cell below gives p50 / p95 / p99 in milliseconds. The 30 Hz cap controls submission. Display intervals can still span multiple refreshes. The two modes share the same 900 camera samples. One display timestamp was unavailable in the first run, leaving 897 valid intervals there and 899 in each other run.

| Mesh | Mode | Display interval | Camera to display | CPU completion wait | GPU execution |
| --- | --- | --- | --- | --- | --- |
| Resident | Blocking | 33.333 / 49.999 / 50.000 | 18.967 / 36.003 / 52.256 | 1.001 / 3.113 / 4.541 | 0.703 / 2.800 / 4.218 |
| Resident | Queued | 33.333 / 33.334 / 50.000 | 26.414 / 42.717 / 43.299 | 0.012 / 0.021 / 0.030 | 0.796 / 2.661 / 3.636 |
| 29 replacements | Queued | 33.333 / 49.999 / 50.000 | 18.946 / 35.677 / 36.735 | 0.011 / 0.019 / 0.027 | 0.497 / 2.586 / 3.704 |
| 29 replacements | Blocking | 33.333 / 50.000 / 66.666 | 32.680 / 49.348 / 49.787 | 1.031 / 2.903 / 4.398 | 0.649 / 2.583 / 4.108 |

Peak uncollected commands were zero and two. Queueing reduced CPU wait on both routes. On the resident route it **increased camera-to-display p95 by 6.714 ms**. With replacements it lowered that figure by 13.671 ms. This is one run per condition on a shared machine. Keep the default synchronous unless the specific game benefits. The clip pairs the 24 untimed poses at 12 fps, blocking on the left and queued on the right. Each original pair matched the offscreen reference before video encoding.
