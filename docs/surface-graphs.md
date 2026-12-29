# Surface graphs

The [surface graph](https://github.com/notakshayp/rakt/issues/250) sets
the color, lighting properties and displacement of a material. A game
can change one instance while a second instance keeps its original
appearance. Use the [look graph](looks.md) for full-screen effects.

## Budgets fixed before implementation

The first target is a MacBook Air. Editing a value on an instance must
produce **zero shader builds** and zero heap allocations for the edit and
subsequent sampling. The initial CPU goal is 4 ms at p95 for a batch of
4,096 samples. This is a measurement to make on a physical Air. Keep
backend compile and device numbers separate from CPU results.

- Limit each material to 16 static versions, including the default. At
  most four independent binary choices are allowed. Cache only versions
  actually requested. Reject a fifth choice before building any program.
- Warn when an active material needs more than two filtered reads (eight
  texel taps) or 96 estimated scalar arithmetic operations per sample.
  Charge each reachable node once. Count four taps for a bilinear lookup.
- Limit an input to 64 KiB, 64 authored nodes, 16 scalar parameters, eight
  maps and four reusable, single-argument functions of up to eight nodes
  each. No recursion. Bound the expanded program to 96 instructions and
  its shared body to 64 KiB. No material-supplied shader text.
- Bound each linear RGB texture sheet to 512 × 512 and the eight-map
  atlas to 8 MiB. Reject malformed sizes and values before indexing.
- Verify brick, water, wet leaves and car paint on a sphere and a mesh
  in a separate game package. Record CPU samples, parameter edits, actual
  builds, cache hits and estimated cost. Physical device timings remain
  open until measured.

The independent recipe control checks all eleven output components and
the vertex position at every sample. Set a maximum absolute error of
0.001 in linear colour or normal components, and 0.001 m in offset, for
the CPU and software-device checks. Compare 64 batches of 4,096 samples
per material and keep control work outside the timing.

## Distance filtering

A distant surface can put many source texels under one pixel. For a
known square footprint call `rakt.surface_graph.filtered(atlas,span)`
once at load time. Pass the returned atlas to the same graph using
`sample` or `dispatch`. It averages each linear RGB sheet independently
and rounds each output channel once. The span must divide the side
exactly and be at least two. An empty atlas or invalid span returns
`.None`. Keep the source atlas for close views. At span four the new
level uses one sixteenth of the original texel storage.

In the exported consumer run `blood run nodecheck.main --release -- --distance`.
It writes `center.png` and `filtered.png` in `prism-results/nodes`.
Both views show the same 384 × 384 brick pattern at 96 × 96. The reference
averages sixteen full graph evaluations per pixel. The 9,216 filtered
pixels must have lower mean absolute linear RGB error than ordinary
bilinear sampling and at most 0.002 error per channel.

This test measures brick albedo. The caller chooses the level. Nonlinear
operations such as normalizing a vector after filtering can differ from
averaging the shaded result. Automatic footprint selection, anisotropy
and physical device costs remain open.

## Try a material

The [studio](../examples/consumer/nodecheck) renders the same material on a
ball and an indexed trefoil mesh. Both are displaced by the graph and lit
by the engine's direct light plus an analytic studio reflection. Together
they have 17,842 vertices and 34,816 triangles. The CPU renders the scene
offline at 1920 × 1080, filters it to 1280 × 720 and draws the captions.
A film shows each material turning over 60 frames
while one live control slides from 5% to 95%. At ten seconds the editor
turns off the fine paint flakes, then reuses the original version. Frames
239, 275 and 311 have the same pose and pigment. The game reads the PNGs
back before encoding. It checks that disabling the layer changes over
1,000 pixels on each object and that returning to the cached program
restores every RGB byte in the central band between the captions.

[Watch the four materials](evidence/surface-graphs.mp4)

| Material | 5% | 95% |
| --- | --- | --- |
| [Brick](../examples/consumer/nodecheck/brick.json) · limewash | ![Fired clay and mortar](evidence/node-0-0.png) | ![Limewashed clay](evidence/node-0-1.png) |
| [Water](../examples/consumer/nodecheck/water.json) · tint | ![Dark water](evidence/node-1-0.png) | ![Turquoise water](evidence/node-1-1.png) |
| [Wet leaves](../examples/consumer/nodecheck/leaves.json) · wetness | ![Dry leaves](evidence/node-2-0.png) | ![Leaves with a wet coat](evidence/node-2-1.png) |
| [Car paint](../examples/consumer/nodecheck/paint.json) · blue pigment | ![Warm metallic paint](evidence/node-3-0.png) | ![Blue metallic paint](evidence/node-3-1.png) |

Use Blood 0.0.19 at the repository root. Create a fresh copy of the
consumer with the public engine files in its kit.

```sh
root="$(mktemp -d)"
cp -R examples/consumer/. "$root/"
tar -cf - LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal | tar -xf - -C "$root/kit"
cd "$root"
blood run nodecheck.main --release -- --stills
blood run nodecheck.main --release -- --edit paint
```

The last command starts an editor. Enter one line at a time. For example,
try this sequence and inspect `prism-results/nodes/live.png` after each
`view`.

```text
0.05
view
0.95
view
alternative
view
default
inspect
quit
```

The first two views use the same build. The alternative drops the second
layer of paint flakes and clears the warning. Returning to the default
uses the cached program. Each reply gives the current control value, an
error string, graph totals and the cost of each node. All commands fit
in 64 bytes. Other starting names are `brick`, `water` and `leaves`.

To author a material without changing Blood, keep the editor open and
edit `nodecheck/paint.json` in that export. Change the parameter's
`value` to `0.75`, save, enter `reload` and then `view`. A changed default
uses the existing shader. Next change the red component of node 5 from
`0.66` to `0.20`. Reload again to build the changed program. Try an invalid
node reference. The editor reports the failure and the next `view` still
uses the prior program and value. Restore the fixture before benchmarking.
Keep the eight maps, first parameter in [0,1] and material ID for these
studio examples. The [maps](../examples/consumer/nodecheck/maps) are
original linear RGB8 tiles, with no download step.

For a smaller starting point, open `--edit brick` on the default
version, save the following as `nodecheck/brick.json` in the export and
enter `reload`. This is a complete material with one limewash control,
no map reads and no alternative version. Node 4 blends the two colors.
The eight-map atlas stays bound so the previous recipe can be restored
with another reload.

```json
{
  "version": 1, "material": 101, "maps": 8, "switches": 0,
  "parameters": [{"min": 0, "max": 1, "value": 0.35}],
  "functions": [],
  "nodes": [
    {"id": 1, "op": "color", "x": 0.44, "y": 0.09, "z": 0.04},
    {"id": 2, "op": "color", "x": 0.81, "y": 0.79, "z": 0.68},
    {"id": 3, "op": "parameter", "slot": 1},
    {"id": 4, "op": "mix", "a": 1, "b": 2, "c": 3},
    {"id": 5, "op": "color", "x": 0.5, "y": 0.5, "z": 1},
    {"id": 6, "op": "scalar", "x": 0},
    {"id": 7, "op": "scalar", "x": 1}
  ],
  "outputs": {
    "base": 4, "normal": 5, "roughness": 7, "metal": 6,
    "offset": 6, "opacity": 7, "coat": 6
  }
}
```

## File format, version 1

The root is a JSON object with exactly eight fields. The version is 1 and
`material` is a positive 32-bit integer. `switches` and `maps` are counts.
`parameters`, `functions` and `nodes` are arrays. The seven `outputs` give
node IDs. All references and slots start at 1. The order of nodes does
not matter. Each node has an integer `id` in 1–64, an `op` and exactly
the fields listed below. Types are scalar, linear RGB color and UV pair.
A literal or parameter bound must be finite and in [−4096,4096].

| Operation | Fields and result |
| --- | --- |
| `scalar`, `color` | `x` for a scalar, or `x,y,z` in [0,1] for color |
| `uv`, `time` | The UV pair or seconds for this sample |
| `parameter` | Scalar from `slot` in the instance |
| `sample` | Repeating bilinear RGB lookup of map `slot` at UV input `a` |
| `add`, `multiply` | Equal types on `a,b`, evaluated component by component |
| `scale` | Input `a` multiplied by scalar `b` |
| `mix` | Blend matching `a,b` with scalar `c` clamped to [0,1] |
| `channel` | Take component `slot` from color or UV `a` |
| `sine` | Sine of scalar `a` in radians |
| `invert`, `clamp` | One minus `a`, or clamp each component of `a` to [0,1] |
| `slide` | Offset UV `a` by scalar inputs `b,c` |
| `switch` | Select matching `a` or `b` with binary choice `slot` |
| `call` | Invoke function `slot` on input `a` |
| `argument` | The only external value inside a function |

A parameter has `min`, `max` and an inclusive default `value`. A function
has `input` (`scalar`, `color` or `uv`), a local `nodes` array with one
`argument` and the local `output` ID. The result type is inferred. A
function has no implicit access to maps, parameters, UV, time, static
choices or other functions. See the reusable wetness curve in
[leaves.json](../examples/consumer/nodecheck/leaves.json).

The two color outputs are `base` and `normal`. Decode the normal from
[0,1] to [−1,1], normalize and fall back to positive tangent Z for near
zero length. The five scalars are `roughness`, `metal`, `offset`,
`opacity` and `coat`. Clamp roughness to [0.05,1], movement along the
vertex normal to ±0.25 m, and the remaining fields to [0,1]. The engine
returns a [surface sample](../engine/surface_light.blood), a coat amount
and the movement. The game chooses the lighting and compositing model.

The reader accepts ASCII names without escapes, limits nesting to ten
levels and tokens to 48 bytes, and rejects duplicate or unknown keys.
It checks the entire graph, even inactive paths, before removing unused
work. Missing references, cycles, unused switch slots and mismatched types
are errors. Function expansion is bounded before pruning. Interpret each
instruction with bounded single-precision registers. The CPU performs
its arithmetic in double precision before rounding a result to a register.

## Engine API and costs

Use [`rakt.surface_graph`](../engine/surface_graph.blood) from a game.

1. `open(text,mask)` checks and builds one selection. Bit 0 selects the
   second input of switch 1. Create independent instances with `instance`.
   `set_value` only touches the supplied instance. It rejects out-of-range
   values before narrowing to single precision.
2. `select` builds a missing version or reuses a cached one. `reload`
   checks a complete replacement with the same material ID. A changed
   default affects new instances only. A structural change replaces the
   cache and invalidates instances from the old structure. Recreate them
   after a successful structural reload. Failed edits keep the earlier
   program usable. A true result from `select` or `reload` means a build
   of the shared program. Compiling it on a device is a separate step.
   Pass `true` as the fourth argument of `reload` to keep the map count,
   parameter count and parameter bounds fixed while editing a live graph.
   The studio uses this setting to keep the active atlas and controls valid.
3. `atlas(side,maps,pixels)` copies exactly `side × side × maps` packed
   `0xRRGGBB` pixels. Side is 1–512. Use `sample` at finite UV and time
   coordinates with magnitude at most 4096. `displace` checks an indexed
   triangle list before returning moved vertices. Supply 3–65,536 points
   and up to 393,216 valid indices. Each finite position component must
   be within ±10⁹ m and each normal length within [10⁻⁶,10⁶]. Rebuild mesh
   tangents after displacement if the game requires them.
4. Read `stats` for versions, cache hits, builds, instruction count and
   totals. `costs` includes disabled nodes with zero cost. A `call` carries
   the cost of its expanded instructions. Each filtered read costs four
   taps and 32 estimated operations. Sine costs eight, slide two and mix
   three per lane plus two. Add, multiply, scale and invert cost one per
   lane. Clamp costs two per lane. Constants, connections, channel picks
   and static selection add zero. These are graph estimates. They exclude
   common output conversion, register bounds and lighting.

| Default recipe | Instructions | Reads | Taps | Estimated ops | Alternative ops |
| --- | ---: | ---: | ---: | ---: | ---: |
| Brick | 17 | 2 | 8 | 83 | 51 |
| Water | 23 | 2 | 8 | 95 | 84 |
| Wet leaves | 14 | 2 | 8 | 75 | 43 |
| Car paint | 19 | 3 | 12 | 121 | 81 |

### Shared shaders

`kernel` returns a checked [shared kernel](shared-shaders.md). Generated
code comes from fixed operations, compiler-assigned register names and
numeric constant bits. The material cannot inject a name, expression or
source text. Use `rakt.shade.write` for GLSL, HLSL or Metal and cache the
resulting pipeline per program. The shared entry name alone does not
identify a program.

`dispatch` checks 1–1,048,576 triples of U, V and time, validates the
instance and atlas, then supplies the packed numbers, float4 coordinates,
output size and X group count. Bind coordinates, the atlas from `texels`
and three writable buffers of `output_bytes` each, followed by the
numbers. Use a dummy word for a graph with zero maps. Run groups of
64 × 1 × 1. The outputs are linear RGB plus roughness, unit normal plus
metalness, and movement in metres plus opacity, coat and a zero pad.
The [Vulkan client](../examples/consumer/nodeverify/main.blood) shows
the exact bindings and reads each result back.

## Reproduce the checks

Run these from the exported consumer. The first check disables the
clock. The second runs on Linux with Vulkan 1.3, validation layers,
headers and glslangValidator.

```sh
blood run nodecheck.main --release -- --untimed
blood run nodeverify.main --release
```

The [CPU control](../examples/consumer/nodecheck/reference.blood) uses
separate equations and four explicit pixel lookups. The first batch also
tests the opposite parameter value to prove that the comparison notices a
wrong edit. The Vulkan check fills all output words with NaNs before each
dispatch and compares eleven components plus the padding. It compiles one
pipeline per recipe and changes values in the same buffers.

Use `blood run rakt.bench` at the repository root on the committed
revision. The [shared row](../bench/surface_graph.blood) includes one
edit, input generation and 4,096 CPU samples in each timed batch, with
storage allocated beforehand. Record nearest-rank p50, p95 and maximum
in ns. The comparison, cache checks, shader builds and eight 1280 × 720
images run outside timing. For each pair at least 20,000 pixels must
change on each side with the captions excluded. The software Vulkan and
physical GPU rows are separate. Skipped backends have no timing result.

For the thirteen-second film use the exported consumer. All images, geometry,
lights, annotations and parameter changes are produced by the Blood game.
FFmpeg only encodes the silent sequence.

```sh
blood run nodecheck.main --release -- --film
cd prism-results/nodes
ffmpeg -framerate 24 -i frame-%d.png -an -c:v libx264 -pix_fmt yuv420p -crf 20 -maxrate 4500k -bufsize 4500k -movflags +faststart surface-graphs.mp4
```

## Observed CPU cost

One isolated Linux x86-64 run on an AMD EPYC 9V45 with a four-CPU quota used the release game at `38f04f7`. Each row covers 64 edits and 262,144 CPU samples. All 256 edits reused the existing shader and made zero measured heap allocations. Reproduce with `blood run nodecheck.main --release -- --benchmark` in the exported consumer.

| Recipe | p50 ms | p95 ms | Slowest ms |
| --- | ---: | ---: | ---: |
| Brick | 0.3808 | 0.4111 | 0.5142 |
| Water | 0.6068 | 0.7773 | 1.4765 |
| Wet leaves | 0.3599 | 0.5477 | 0.9847 |
| Car paint | 0.5103 | 0.5986 | 0.7619 |

## Limits

This is a CPU editor with an offline preview. The cost of submitting a draw, rasterizing a full-screen material and recompiling a new graph is outside the value-edit measurement. The operation count is an estimate. The four recipes use one editable scalar per instance. The command-line editor previews the first slot and can reload its file. The software Vulkan check validates the generated calculation. Native Metal, D3D12 and physical GPU execution and MacBook Air timing remain unmeasured.
