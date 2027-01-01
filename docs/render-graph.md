# Render graph

[Dusk](../examples/graph/dusk/beacon.blood) is a separate Blood game. The horizon, lighthouse and overlapping ridge use pass IDs 42, 71 and 93. The game declares them backwards and supplies dependencies. The lighthouse is closer than the last ridge. A depth reset between draws would hide the tower.

| Three groups | One group |
| --- | --- |
| ![Dusk lighthouse, split CPU draws](evidence/dusk-split.png) | ![Dusk lighthouse, fused CPU draws](evidence/dusk-fused.png) |

[Blood 0.0.19 on Linux x86-64 at `0908a69e814d`](https://github.com/notakshayp/rakt/actions/runs/51524270858/job/159235075967) produced these two images. All 57,600 linear RGB pixels matched exactly. The schedule charged 2,073,600 attachment bytes for split groups and 230,400 for the fused group. Both CPU plans kept 460,800 bytes of logical attachments live at peak.

| Pass ID | Split CPU ns | Fused CPU ns |
| ---: | ---: | ---: |
| 42 | 1267069 | 1124977 |
| 71 | 473424 | 243256 |
| 93 | 288153 | 248022 |

These are single observations from the [captured timestamps](evidence/dusk.json). They include the copies at the start of split passes 71 and 93. Both GPU timestamp fields are null. The Apple silicon run remains pending.

## Author and compile

Create a [`rakt.graph.Graph`](../engine/render_graph.blood) with up to 256 resources and 256 passes. IDs must be nonzero and unique within their lists. Use `compile(graph,capabilities,optimize)` to validate and [schedule](../engine/graph_schedule.blood) the graph before any device calls.

- A resource declares its linear format, dimensions, samples and layers. BGRA8, RGBA8 and Depth32 each occupy four bytes per sample. RGBA16Float occupies eight and requires `hdr`. The compiler allows one sample or four with `msaa4`. A multisample image needs a separate single-sample resolve before sampling. Array resources are sampled inputs in this version.
- Imported contents are defined at entry. Exported contents must survive the last pass. A transient resource is internal and eligible for tile storage. The compiler keeps ordinary backing whenever a later group, a sampled input or an attachment store needs the data.
- A pass declares its predecessor IDs in `after`, sampled IDs in `reads`, one color attachment and optional depth. Each attachment starts with clear or load and ends with store or discard. The depth extent and sample count must match color. A load after discard is illegal even inside a candidate fused group. A fresh clear starts a new value.
- All conflicting reads and writes require an explicit ordering path. The compiler rejects cycles, unordered hazards, undeclared reads, feedback through a sampled binding, uninitialized loads and unsupported requirements. Unrelated passes break ties by ascending ID. Fusion can join adjacent passes with the same attachments only when each previous store feeds the next load. It preserves logical IDs and order.

Each `Step` records the original pass index, pass ID, physical group and feature choices. A `Lifetime` gives inclusive first and last logical indices, payload bytes and tile eligibility for this schedule. The [standard scene adapter](../engine/graph_schedule.blood) takes `rakt.spatial.SceneViews`. It models the render targets used by the shadow, mirror, camera and material resolve stages. The resolve samples light depth, reflection color and both camera targets. Only shadow color and reflection depth can be discarded early. This adapter describes attachment use. It leaves the existing scene encoder and game material bindings unchanged.

## Capability contract

Fill `Capabilities` from a target probe. All features default to false. `backend` labels a profile and never enables a feature on its own. A presenter's display mode, queue availability, input, audio and storage belong to the wider packaging report. Keep these probe results separate from the graph's graphics requirements.

| Request | Metal | Vulkan mapping | D3D12 mapping | Preferred fallback |
| --- | --- | --- | --- | --- |
| Consecutive attachments | One render encoder | Render pass and subpasses with dependencies | BeginRenderPass and EndRenderPass with matching access | Separate passes with stores and loads |
| Discarded local attachment | Memoryless texture with render-target usage | Transient attachment, lazily allocated where supported | Ordinary resource with discard at end | Private backing |
| Same-pixel color input | Framebuffer fetch variant | Input attachment from an earlier subpass | Snapshot SRV on the baseline profile | Split first, copy the full color payload, sample the copy |
| Indirect arguments | Indirect indexed draw | vkCmdDrawIndexedIndirect | ExecuteIndirect | Expand validated arguments into direct draws |
| Sampled array | texture2d_array | Array image view | Texture2DArray SRV | One ordinary texture and binding per slice |

`Prefer` selects a named alternate route when a feature is missing. `Require` fails before play. A snapshot needs single-sample loaded color. It adds its own live allocation and a full read plus write to the traffic estimate. Use only with shaders whose input is the prior pass's color. The compiler describes these routes, while a backend must supply compatible shader variants and bindings. The current [executable raster subset](../engine/graph_raster.blood) rejects feature-bearing draws and sampled textures. The [shared draw and compute path](render-list.md) implements the indexed stack followed by ordered filters on CPU, Vulkan, Metal and D3D12. Software Vulkan executes the matched capture offline.

See Apple's [tile-rendering guidance](https://developer.apple.com/videos/play/wwdc2020/10632/), the Khronos [subpass comparison](https://docs.vulkan.org/samples/latest/samples/performance/subpasses/README.html) and Microsoft's [render pass](https://learn.microsoft.com/en-us/windows/desktop/direct3d12/direct3d-12-render-passes) and [indirect drawing](https://learn.microsoft.com/en-us/windows/win32/direct3d12/indirect-drawing) references.

## Execute a draw stack

The three executors accept an exported linear BGRA8 color target and a Depth32 target, in that order. Each draw uses one indexed mesh. Both attachments clear together, then load for subsequent draws. Color is stored at the end and depth discarded. Supply layers in declaration order. No native texture, buffer or encoder handle enters game code.

- `capture_cpu` accepts an array of `rakt.graph.Layer` meshes, a camera and an optimization flag. It accepts integer multiples of 320 × 180 through 1920 × 1080. Split draws copy the color and reciprocal depth buffers at group boundaries. Fused draws reuse them in place. The software rasterizer keeps double precision depth.
- [`vulkan.capture_graph`](../examples/consumer/vulkan/graph.blood) takes that same graph, layer list, camera and optimization flag. The host opens one pipeline and reuses it for different sizes. The [shared check](graph-capture.md) compares four pictures per view, with exact RGB at every pixel.
- [`rakt.mac.capture_graph`](../platform/graph.blood) uses the public indexed renderer, resident chunk handles, the same camera and graph. It blocks on completion and refuses pending frames, stale chunks and incompatible pipelines. For an Apple7-family GPU, the probe enables tile eligibility. The public `graph_trial` helper opens the device, uploads each layer once, runs both schedules and releases the renderer. The optimized depth descriptor requests memoryless storage with render-target usage only. Its storage mode is checked after allocation. A device without that capability uses private backing. The Metal proof requires the memoryless route.
- `compare(a,b,tolerance)` verifies pass IDs and order, dimensions and every RGB channel in normalized linear units. Alpha is unused. Dusk permits one 8-bit code per channel and checks three representative pixels as a control.

## Reproduce

Run `blood run rakt.bench` on the committed checkout. The portable suite exports the SDK into a fresh game workspace. To inspect it separately run these commands with Blood 0.0.19.

```sh
set -e
stage=$(mktemp -d)
git archive HEAD examples/graph examples/consumer/kit | tar -xf - -C "$stage"
game="$stage/examples/graph"
cp -R "$stage/examples/consumer/kit" "$game/kit"
git archive HEAD LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal platform/graph.blood | tar -xf - -C "$game/kit"
cd "$game"
blood check
blood test
blood run dusk.inspect
blood run dusk.route
```

The inspector plans native and fallback profiles without running a GPU. The CPU route writes `graph-cpu/split.png` and `graph-cpu/fused.png` plus a JSON line with both schedules, start and end timestamps for every pass and a difference report. It also writes the [generated vertex and fragment sources](../engine/graph_shaders.blood) in all three languages. The Metal bundle below uses that output.

## Device check

On an Apple silicon desktop run `blood run rakt.bench -- --metal`. The suite packages and signs Dusk locally and checks two captures. To repeat Dusk only, continue in the standalone workspace.

```sh
app=Dusk.app/Contents
mkdir -p "$app/MacOS" "$app/Resources"
cp dusk/Info.plist "$app"
cp graph-cpu/dusk.metal "$app/Resources"
blood build dusk.main -o "$app/MacOS/dusk"
codesign --force --sign - Dusk.app
codesign --verify --strict Dusk.app
open -n -W Dusk.app
cat graph-metal/report.json
```

`timestamps` are CPU monotonic nanoseconds spent executing software draws or encoding Metal work. The Metal proof also requires valid command-buffer GPU start and end timestamps in seconds. It does not infer individual GPU pass times. `attachment_bytes` counts logical loads and stores across physical groups, plus explicit snapshot copies. `peak_live_bytes` and `peak_tile_bytes` sum full declared attachment payloads over overlapping groups. Tile bytes are a full-image equivalent. These estimates exclude allocator overhead, physical tile dimensions, driver compression, temporary CPU copies and unrelated resources.

### Apple M5 capture

The [combined standalone run](https://github.com/notakshayp/rakt/commit/f440e952a0d5e65a1ec993c77e005bb6d465d23e) used the same graph compiler, Dusk source and Metal encoder. Blood 0.0.19 ran the desktop suite on Darwin arm64. The [device report](evidence/dusk-metal.json) includes the declared lifetimes, CPU encoding spans by pass and whole-command GPU timestamps. Both paths drew passes 42, 71 and 93 in that order. All 57,600 linear pixels matched exactly at a tolerance of 1/255.

| Split into three groups | Fused into one group |
| --- | --- |
| ![Split Metal lighthouse](evidence/dusk-metal-split.png) | ![Fused Metal lighthouse](evidence/dusk-metal-fused.png) |
| 2,073,600 logical attachment bytes | 230,400 logical attachment bytes |
| 460,800 B live, zero tile-local | 230,400 B live, 230,400 B tile-local |
| 63.875 µs GPU | 18.375 µs GPU |

The optimized encoder verified memoryless storage on the depth texture. These timings cover one command per schedule, split first. They do not establish a sustained speedup. See the [current cross-platform checks](render-list.md) for Vulkan and D3D12 coverage.
