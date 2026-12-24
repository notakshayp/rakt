# Author and inspect a look

[Graph and scheduler](../engine/look_graph.blood) · [Pixel contract](../engine/look_pixels.blood) · [Metal host](../engine/look_metal.blood) · [Shader](../engine/look.metal) · [Prism presets](../examples/consumer/prism/looks.json)

Prism draws a covered market with a wet stone floor, stacked crates and a bright sign. The camera travels sideways, cuts on tick 3 and changes resolution on tick 5. The neutral, cinematic and cel-shaded versions use the same geometry and poses. The [game](../examples/consumer/prism/look_scene.blood) supplies its palette, stable material IDs, surface response, movement and overlay. The engine owns all image operations.

## Run a clean consumer

Use Blood 0.0.19. Run the following commands from a committed checkout to build a separate project with just the SDK and examples.

```sh
set -e
stage=$(mktemp -d)
git archive HEAD examples/consumer | tar -xf - -C "$stage"
root="$stage/examples/consumer"
git archive HEAD LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal | tar -xf - -C "$root/kit"
cd "$root"
blood run prism.looks
blood build prism.look_editor -o look-editor
./look-editor cinematic save cel undo view
./look-editor open view
blood run prism.workshop -- look
```

Inspect the captures under `prism-results/looks` and the edited still at `prism-results/look-preview.png`. In the workshop, type `neutral`, `cinematic`, `cel` or paste one complete JSON graph on one line. Use `view` to render a still, `inspect` to read the graph and costs, `undo` to exchange the last two states, `save` and `open` for `prism-results/look-editor.json`, and `quit` to exit. The command-line editor accepts the same sequence as separate arguments. Use a trusted export. The save command replaces the game's local look file.

## Agent and JSON CLI

The session holds one graph independently of the game. Start a fresh `./rakt session --json` from the built root. The following lines apply an ink outline, inspect the plan and capture the result.

```jsonl
{"name":"session_start","arguments":{"scene":"bell","expected_revision":0,"request_id":"s"}}
{"name":"look_edit","arguments":{"expected_revision":1,"request_id":"outline","graph":{"version":1,"enabled":true,"output":1,"transform":"linear","ui":"after","nodes":[{"id":1,"kind":"ink","source":0,"other":0,"on":true,"strength":1,"threshold":0.5,"radius":1,"low":394773,"mid":8421504,"high":16777215}]}}}
{"name":"look_inspect","arguments":{}}
{"name":"look_capture","arguments":{}}
```

CLI and MCP use the same registry. `look_preview` takes only `graph`, validates a private candidate and returns its plan. Save the graph from `look_inspect` in the standalone editor for reuse. In a live bell or silent scene, `look_capture` reads base colors, face normals, depth and IDs at the current tick. It returns a 320 × 180 PNG, with no temporal accumulation between requests. It leaves the original game view and simulation unchanged. The CLI returns base64 and MCP returns an image block. Only the standalone editor manages files.

## Version-one contract

Call `rakt.look.parse` on a JSON object or construct a typed `Graph`. The six top-level fields and all eleven node fields shown above are mandatory on the wire. Graphs have up to 24 unique node IDs in 1–24. Zero means the scene input. Each `source` and the graph's `output` point to a color. Only a mix can have a nonzero `other`. Reject invalid IDs, cycles, dangling references, unsupported versions and nonfinite parameters before applying the edit. `enabled:false` skips all graph operations and transforms. `on:false` routes that node's primary source directly to its consumers.

Use `compile` for a plan and `inspect` for a JSON report. The scheduler prunes unreachable branches, aliases identities and disabled nodes, and fuses a point operation when the prior output has a single consumer. It reserves each destination before releasing the last use of its inputs. Slot zero is the immutable source. `targets` counts the shared working images. `taps_per_pixel` is a static count of color and history reads, excluding auxiliary fields and display conversion.

| Operation | Inputs and settings |
| --- | --- |
| identity | Forward the source without allocating a target |
| toon | Choose a dark, middle or bright ramp tint from the world normal and threshold, excluding ID zero |
| ink | Test four neighbors for a change in ID, depth over the threshold in metres, or a squared normal difference above 0.3. Use the low color |
| lut | Interpolate a per-channel lookup table at 0, 0.5 and 1 using low, mid and high. Preserve highlight excess above 1 |
| grain | Use a repeatable signed perturbation from the pixel and tick |
| fog | Blend toward high using depth divided by depth plus the threshold in metres |
| exposure | Increase linear light up to fourfold |
| bloom | Add the positive excess of a four-neighbor mean above the linear threshold |
| focus | Increase four-neighbor blur with distance from the focus depth, reaching full blur at a 4 m difference |
| lens | Shift red and blue toward opposite horizontal neighbors according to the side of the lens |
| history | Blend with the previous linear result at the motion-offset pixel |
| mix | Blend the primary source with the independent `other` branch |

Each operation blends by `strength` in 0–1. Colors are packed 24-bit linear RGB samples. `radius` is 1–16 whole pixels with edge clamping. `threshold` is 0–10,000. Point operations can leave these unused fields at the example defaults.

Pass a bottom-up `Frame` and one `History` per stream to `render` or `render_metal`. Each required field must have exactly width × height samples. Supply linear RGB channels in 0–65,504, positive axial depth in metres or zero, world-normal components in −1–1, 32-bit IDs, and signed offsets to the prior pixel. Motion is limited to ±4,096 pixels per axis. The report lists the inputs read by the plan. The first frame, an explicit cut, a gap in ticks, a resolution change or a changed graph resets history. The extent limit is 4,096 per side, 4,194,304 pixels and 16,777,216 pixels across source and transient slots.

`ui:before` draws opaque overlay pixels into linear scene color before processing. `ui:after` places display RGB after the final transform. Linear output clamps and rounds to eight bits per channel. The sRGB mode also applies the sRGB transfer curve. Filmic applies x/(1+x) before sRGB. History retains linear color before display conversion. The disabled path copies the overlay last.

## Apple Silicon and portable checks

On an Apple Silicon desktop run `blood run rakt.bench -- --metal` from the repository. The suite builds and signs `LookCheck.app` with the graph data and shader, then launches the look check through `prism.main`. Use `--desktop` instead of `--metal` to open the app manually when prompted. For a custom game, call `open_metal` with a device and the reviewed shader source, reuse the device for `render_metal`, and finish with `close_metal`. The driver uses the existing Cocoa bindings. It uploads the scene and auxiliary fields, schedules one fullscreen draw per compiled pass using [RGBA32Float targets](https://developer.apple.com/documentation/metal/mtlpixelformat/rgba32float), and reads back the final linear image before shared display conversion. Identity plans need no draw. The sample is a synchronous capture path.

Run `blood run rakt.bench` for the portable checks. On Apple Silicon this builds the app and skips its graphical launch. Each backend processes 21 images. Five poses per preset use 160 × 90 and the last two use 320 × 180. The independent off check compares all 561,600 packed pixels with the original render and requires the final portable off PNG to match the neutral PNG byte for byte. At two consecutive poses, disable every authored operation in turn and compare against separately removing it and reconnecting its consumers. Require a visible difference from the enabled graph. Controls also check a 3.5 linear red highlight, pre- and post-effect overlay placement and cold-frame parity on ticks 0, 3 and 5.

Read **Look graph** and **Look graph on Metal** in the report. The per-preset rows include capture hashes, graph cost, frame counts and total elapsed nanoseconds. The reported transient size is the peak logical working image payload, 24 bytes per CPU pixel or 16 per Metal pixel, excluding inputs, history, display buffers and allocator overhead. Device time uses available command buffer timestamps in microseconds. A zero timestamp total is unavailable. The Metal comparison permits one display code per channel against the reference. The neutral and disabled paths require exact equality. The run directory retains paired poses 2 and 6 under `looks` and, after a hardware run, `look-metal`. CPU checks alone establish no device result.

### Apple M5 route

The [combined desktop export](https://github.com/notakshayp/rakt/commit/f440e952a0d5e65a1ec993c77e005bb6d465d23e) ran the same look implementation, graph data and shaders with Blood 0.0.19. The [device report](evidence/looks-metal/result.json) covers seven poses per preset. At each pose the bypass output preserved the source bytes, for 561,600 exact pixels across the three presets. All twelve individual disable tests passed.

| Neutral | Cinematic | Cel |
| --- | --- | --- |
| ![Neutral at 2](evidence/looks-metal/neutral-2.png) | ![Cinematic at 2](evidence/looks-metal/cinematic-2.png) | ![Cel at 2](evidence/looks-metal/cel-2.png) |
| ![Neutral at 6](evidence/looks-metal/neutral-6.png) | ![Cinematic at 6](evidence/looks-metal/cinematic-6.png) | ![Cel at 6](evidence/looks-metal/cel-6.png) |

Cinematic reset history at frames 0, 3 and 5 and peaked at 1,843,200 logical transient bytes. Cel needed 2,764,800 B. The respective effect totals were 25,552 and 37,868 µs on the GPU. The neutral graph produced no effect commands. The linear input highlight reached 3.5 and the cinematic output reached 6.618 before display conversion. Both active looks changed 187,088 of 187,200 pixels while preserving the overlay. These diagnostic totals include two image sizes and should not be extrapolated to display frame rates.
