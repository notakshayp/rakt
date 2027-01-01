# One source for every graphics language

[Code](../engine/shade.blood) · [Calculations](../engine/kernels.blood) · [Check](../bench/shade.blood)

Metal, Vulkan and Direct3D 12 each want calculations in their own language. `rakt.shade` takes one body and writes all three texts: Metal, GLSL and HLSL.

![Contact shadows of a gallery, from the CPU and from a Vulkan device](evidence/shared-shaders.png)

Left: the CPU reference. Right: the same calculation on a device.

## Write a calculation

A `Kernel` has a name, lists, numbers, a group size and a body. The body names its lists and numbers directly:

```blood
let k = rakt.shade.Kernel {name:"brighten",
    lists:[.{name:"dots",of:.Float4},.{name:"lit",of:.Float,written:true}],
    numbers:[.{name:"count",of:.Uint},.{name:"gain",of:.Float}],group:[64,1,1],
    body:"void run(uint3 id) { if (id.x < count) lit[id.x] = saturate(dots[id.x].x*gain); }"}
let text = rakt.shade.write(k,.Metal)
```

1. Write in the part of C that the three share. Types are `float`, `float2` to `float4`, `uint`, `uint2` to `uint4` and `int`.
2. Use `mix`, `fract`, `saturate`, `atan2`, `wrap` for a remainder, and `bits_of` and `float_of` to see a number as bits.
3. An argument that a helper changes is `INOUT(float3) p`.
4. `pack` turns the numbers of a call into bytes, in order. It refuses what does not fit the type.

`problem` tells what is wrong before any compiler runs. A word that one language lacks or reads in another way is refused for all of them, with what to write instead.

`tongue_of` gives the language of a backend in [`rakt.graph`](render-graph.md). `rakt.kernels` holds the calculations of the engine itself. Each follows its CPU reference line by line, in single precision.

## Check it

For older comparisons below that copy individual `shadecheck` files into
an earlier SDK, take those files from the [consumer at c722ce3](https://github.com/notakshayp/rakt/tree/c722ce3906fa8c0d787c4c7eb42a7c001f9f49c3/examples/consumer/shadecheck)
unless a different revision is specified. The current runner also uses the
new shadow and history APIs.

```sh
blood run shadewrite.main
blood run shadecheck.main --release
blood run shadecheck.main --release -- frustum
```

The first writes every text to `prism-results/shade`. The second runs contact shadows, their smoothing, reflections, fog, bounced light, talking heads, upscaling, lamp and sun depth, lighting and decals on a Vulkan device and compares them with the CPU. The third checks [stable draw-list compaction](draw-list.md#device-frustum-candidates) on the same device. It needs what [Linux](linux-vulkan.md#what-you-need) needs.

| Measured in three views of 320 × 180 | Contact shadows | Smoothed |
| --- | ---: | ---: |
| Mean difference from the CPU, of 1 | 0.00002 | 0.00001 |
| Pixels that differ by more than 0.01, of 172,800 | 2 | 0 |
| Largest difference | 0.11 | 0.007 |

Two pixels lie on a border where single precision picks the neighbour. Each stage uses 900 groups in one dispatch. Depth, normals, both outputs and parameters took 1,382,464 and 1,382,452 bytes with a 2 MiB limit per stage.

`rakt.kernels.fog` and `fog_sum` do the work of [`rakt.haze.fill`](fog-and-clouds.md). `rakt.haze.fog_numbers`, `rakt.haze.puff_rows`, `rakt.lamps.lamp_rows`, `lamp_tiles` and `sun_rows` prepare what they read. The device keeps the boxes of the frame before.

| Measured in six frames of 110,592 boxes, with a moving lamp and an opening door | Result |
| --- | ---: |
| Difference in light, of the mean, largest frame | 0.0002% |
| Difference in the sums along each ray, largest frame | 0.0002% |
| Boxes that differ by more than 2% | 0 |
| Difference in light when one number of the call is 20% wrong | 1% to 16% |
| Time on a software device with four cores, and on one core of the CPU | 7 to 14 ms, 36 to 54 ms |
| Calls and memory of a frame, and the limits of the check | 2 calls, 30.8 MiB. At most 2 and 32 MiB |

About 16 MiB of it is the shadow picture of the lamps, and 8 MiB the two of the sun.

In very thin fog `1-exp(-x)` loses its digits in single precision. `fog_sum` uses a short series there. Difference in the sums, of the mean:

| Even air, thickness a metre | Plain formula | Series |
| ---: | ---: | ---: |
| 0 | 0 | 0 |
| 0.0000001 | 663% to 667% | 0.0001% |
| 0.000001 | 44% | 0.0001% |
| 0.0001 | 0.5% | 0.0001% |

All results are finite. What passes through the fog differs by at most 0.000003.

`rakt.kernels.glow_rays`, `glow_mix` and `glow_store` do the work of [`rakt.bounce.update`](bounced-light.md#on-a-graphics-device). They follow rays through the tree of boxes that the CPU builds. The device keeps the light of all probes.

| Measured after 10, 20, 30 and 40 frames | House, a door opens | Tunnel, a car with lamps |
| --- | ---: | ---: |
| Probes and rays in a frame | up to 256, 32,768 | up to 1,024, 131,072 |
| Difference in light on surfaces, of the mean, largest | 0.00002% | 0.00004% |
| Largest difference at one place, of the mean | 0.003% | 0.003% |
| Difference in light when sky and sun are 10% wrong | 2% to 5% | not tried |
| Time on a software device with four cores | 23 to 27 ms | 73 to 76 ms |
| Time of the CPU version on one core | 34 to 43 ms | 106 to 127 ms |

Each frame asks for 24 calls at most. The device holds 4.1 MiB for the house and 8.1 MiB for the tunnel. The check allows 24 calls and 16 MiB.

### Bounced light at large world origins

Use `rakt.bounce.device_frame` to prepare the three dispatches. It rebases bounding boxes, triangle origins, lamps and probe positions in Blood before they are packed as single precision. The origin shifts by whole ring widths, so stored light keeps its probe slots as the grid moves. The CPU reference still uses world coordinates.

With Blood 0.0.19 and [Vulkan validation](linux-vulkan.md#what-you-need), run these in the exported consumer.

```sh
blood run shadecheck.main --release -- glow-origin absolute    # Exit 1
blood run shadecheck.main --release -- glow-origin             # Exit 0
blood run shadecheck.main --release -- glow-origin nonaligned  # Exit 0
```

Both ring widths compare 500 surfaces after ten frames at each origin. The 16-wide ring preserves its slots and ray seeds across a translation of 20,971,520 cells. The 13-wide ring changes them. Each CPU reference uses the world and probes at its corresponding origin.

A probe that only appears to face a surface because of rounding can get a tiny positive weight and override the fallback to other probes. The CPU sampler and the shared shader now use the same angular margin around tangent probes. The shader also projects a reconstructed ray hit back onto the selected triangle plane before sampling the lighting.

| Grid width | House origin (m) | Relative light error on [df9530a](https://github.com/notakshayp/rakt/commit/df9530a3cb5fd561cda834996c878e5081680b79) | Relative light error after |
| ---: | ---: | ---: | ---: |
| 16 | 0 | 0.03322761% | 0.00000976% |
| 16 | 16,777,216 | 0.02267990% | 0.00001007% |
| 16 | −16,777,216 | 0.02251978% | 0.00001005% |
| 13 | 0 | 0.00001624% | 0.00001584% |
| 13 | 16,777,216 | 0.03993311% | 0.00001875% |
| 13 | −16,777,216 | 0.06343200% | 0.00001085% |

On validation-enabled llvmpipe, the 13-wide check changed from exit 1 to exit 0. Every origin still used 24 dispatches and 256 probe rows, with 5,015,340 buffer bytes for width 16 and 4,283,532 for width 13. Validation stderr was empty. The shared suite checks both widths against the same 0.05% light and stored-probe limits.

### Opening the door at a large origin

In the same export, run `blood run shadecheck.main --release -- glow-origin moving`. The house opens its sliding door on frames 21–30. At frames 10 and 20, the ray across the closed position must hit and the ray across the open position must clear. At frames 30 and 40, the results must swap. The two short CPU ray queries stop before the wall. The Vulkan run independently compares light at 500 surfaces and the stored probes at each reported frame.

On [423bfef](https://github.com/notakshayp/rakt/commit/423bfefb346bc445d48df9cdc464e6252c7b8f2d), opening the door in a translated house rebuilt the door at world zero and notified both probe grids there. That left both door positions clear at frames 30 and 40 for both distant houses, even though the device agreed closely with the CPU. The updated Blood consumer uses the house origin for the animated door and for both probe invalidations. To reproduce the original result while keeping the measurements, set the two origins in the door update block of `shade_glow_step` to `0.0` and rerun the same command.

On llvmpipe (LLVM 19.1.7) with Vulkan validation, the moving run changed from exit 1 to exit 0. The obstruction results below are the same at frames 30 and 40. Mean light is the CPU reference at frame 30.

| House origin (m) | Open position blocked before | Open position blocked after | Mean light before → after |
| ---: | --- | --- | ---: |
| 0 | Yes | Yes | 0.131209 → 0.131209 |
| 16,777,216 | No | Yes | 0.146260 → 0.131022 |
| −16,777,216 | No | Yes | 0.147947 → 0.131244 |

The corrected run checked 6,000 surface samples across 12 reports. The maximum relative surface and stored-probe errors were 0.00001007% and 0.00001261%, with at most 24 dispatches and 5,015,340 buffer bytes per reported frame. Validation stderr was empty in both runs.

The stationary 13-wide and 16-wide houses and the moving tunnel remain separate controls. Arbitrary offsets, physical GPU execution and live Metal timing remain open. [Issue #209](https://github.com/notakshayp/rakt/issues/209)

### Bounced-light error cleanup

Use the [exported SDK](metal-consumer.md#check-assets-before-opening-metal),
Blood 0.0.19 and [Vulkan validation](linux-vulkan.md#what-you-need).

```sh
export VK_LAYER_DUPLICATE_MESSAGE_LIMIT=100
blood run shadecheck.main --release -- glow-cleanup allocation
blood run shadecheck.main --release -- glow-cleanup dispatch
blood run shadecheck.main --release -- glow-cleanup pending
blood run shadecheck.main --release -- glow-origin moving
```

The allocation fixture refuses the 13th buffer before it is created. The
dispatch fixture records one compute dispatch, then requests 65,536 groups.
The command recorder refuses the oversized count before it calls Vulkan.
Both fixtures preserve the original error and report zero output rows.
The shared suite requires both output streams to be free of validation
messages. The normal route checks 12 reports across the three house origins.

The `pending` fixture submits an actual frame and simulates a fence timeout (2) followed by a device idle allocation error (-1). Neither result proves that the buffers can be freed. The submitter retains all buffers and pipelines until [the same Vulkan fence completes](https://docs.vulkan.org/refpages/latest/refpages/source/vkWaitForFences.html) or the device reports loss. Persistent driver errors can therefore block cleanup. A real second submission reuses the command buffer and the reset fence. On llvmpipe with validation 1.4.309 the fixture returned the original timeout, published no frame and produced no validation messages.

```json
{"ok":true,"software":true,"fault":"vkWaitForFences took too long (vkDeviceWaitIdle -1, fence completed)","code":2,"rows":0,"simulated_waits":true,"reused":true}
```

For the success-only control, use the revised test commands and move the
retained-buffer, frame-buffer and pipeline releases in `glow_on` back to the
ends of their successful paths. Keep device shutdown in its scope so Vulkan
can report surviving resources.

The [native software run](https://github.com/notakshayp/rakt/actions/runs/52776275919/job/163353486662)
used Blood 0.0.19, llvmpipe with LLVM 20.1.2 and Khronos validation 1.3.275.

| Live objects reported at device shutdown | Success-only release | Release on exit |
| --- | ---: | ---: |
| Allocation refusal | 30 (12 buffers, 12 allocations, 3 pipelines, 3 shader modules) | 0 |
| Oversized dispatch refusal | 48 (21 buffers, 21 allocations, 3 pipelines, 3 shader modules) | 0 |

Both versions returned code `-1` with zero frame rows for each refusal. All
non-timing fields matched across the normal route's 12 reports and 6,000
surface samples. These fixtures exercise setup and command recording on
software Vulkan for [#209](https://github.com/notakshayp/rakt/issues/209).

### Screen-space reflections

`rakt.kernels.mirror`, `smooth_colors` and `steady` do the work of [`rakt.nearby.reflect`, `smooth` and `settle`](contact-and-reflections.md). `rakt.nearby.mirror_numbers`, `probe_rows` and `steady_numbers` prepare what they read. The device blends its own frames.

| Measured in eight frames of 57,600 pixels with a moving eye, about 15,000 of them reflect | Result |
| --- | ---: |
| Difference of the finished reflections, of the mean, largest frame | 0.05% |
| Pixels where the ray met another thing, largest frame | 3 |
| Rays that the screen answered, difference to the CPU | at most 1 of 12,000 |
| Difference when the probe stands half a metre off | 11% to 12% |
| Time on a software device with four cores, and on one core of the CPU | 8 to 12 ms, 19 to 23 ms |
| Calls and memory of a frame, and the limits of the check | 3 calls, 6.5 MiB. At most 3 and 16 MiB |

Times are from three runs one after the other on an idle host, without the first frame. That one has no past to read, and takes 12 to 13 ms on the CPU. Single precision sends a few rays past an edge that the CPU still meets.

### Boxed reflection probes at a large origin

In the exported consumer, run this probe-only check with Blood 0.0.19.

```sh
blood run shadecheck.main --release -- probe-origin
```

For the baseline, copy `shadecheck/main.blood` and
`shadecheck/probe_origin.blood` into a standalone consumer exported from
[c6b264c](https://github.com/notakshayp/rakt/commit/c6b264c42c7f898f48c92f3fdd7ca419f4461ee8).

The view looks at a plane four metres away. It takes colour from a boxed
probe with a directional gradient and zero screen-space hits. Translate the
camera, plane and probe together to move the comparison to each world
origin. On llvmpipe (LLVM 19.1.7), the 128 pixels at each origin gave these
counts against the CPU reference at a linear RGB channel tolerance of 0.00001.

| Origin | Different pixels before | Different pixels after | Maximum channel error before | Maximum channel error after |
| ---: | ---: | ---: | ---: | ---: |
| 0 m | 0 | 0 | 1.19 × 10⁻⁷ | 1.19 × 10⁻⁷ |
| 16,777,216 m | 128 | 0 | 0.702439 | 1.19 × 10⁻⁷ |
| −16,777,216 m | 128 | 0 | 0.572079 | 1.19 × 10⁻⁷ |

Both runs had one dispatch and used 16,624 bytes of buffers per origin,
with empty validation stderr. The baseline returns 1 and the corrected
run returns 0. The host now subtracts the camera from the probe centre and
box before converting to single precision. The screen rays, shader and binding
layout are unchanged. The check covers software Vulkan correctness for
[#209](https://github.com/notakshayp/rakt/issues/209). Physical GPU timing is
outside this test.

### Check boxed reflection cleanup on a failed pass

In the exported SDK, enable Vulkan validation and run with Blood 0.0.19.

```sh
VK_LAYER_DUPLICATE_MESSAGE_LIMIT=100 blood run shadecheck.main --release -- probe-origin-cleanup
```

The fixture refuses the sixth buffer, then tries a zero-count dispatch after
all six buffers are present. Require both refusal flags and no Vulkan
validation messages on either stream. The shared benchmark checks both
streams even when the fixture exits zero.

For the control on [27a3c49](https://github.com/notakshayp/rakt/commit/27a3c49ffd703affcb024bf8ba4f1d99a56ffe8a),
copy the revised `shadecheck/main.blood` and `shadecheck/probe_origin.blood`
into an exported SDK. Move only the deferred buffer release back to the
successful end of `probe_origin_row`. On validation-enabled llvmpipe
(LLVM 19.1.7), five buffers and their memory allocations survived the
allocation refusal. Six more buffers and allocations survived the dispatch
refusal. There were 22 live-object reports before the fix and zero after it.
The normal `probe-origin` report is byte-identical across all three origins.
This is a software Vulkan check for [#209](https://github.com/notakshayp/rakt/issues/209).

### Reflection history at a large origin

Run the focused check in the exported consumer with Blood 0.0.19.

```sh
blood run shadecheck.main --release -- mirror-history
```

For the baseline, copy `shadecheck/main.blood` and
`shadecheck/mirror_history.blood` into a consumer exported from
[8a8539c](https://github.com/notakshayp/rakt/commit/8a8539cc824f953c60ddccb7ae80f0430ea100ec).

The camera moves half a metre across a flat surface eight metres away.
The CPU releases the rightmost column because it is newly visible.
Both paths reproject their own prior frame. The check compares all
256 pixels in both frames and requires a maximum linear RGB channel
error of 0.00001.

| Camera origin on llvmpipe | History pixels, CPU | History pixels, earlier shader inputs | History pixels, current shader inputs |
| --- | ---: | ---: | ---: |
| 0 m | 248 | 248 | 248 |
| 16,777,216 m | 248 | 256 | 248 |

At the far origin the earlier run returned 1 with 256 different pixels,
a maximum channel error of 0.0078125 and history age 2 at the right edge.
The current run returned 0 with zero differences at either origin and
age 1 at the edge. Both used two dispatches and at most 16,500 bytes of
Vulkan buffers per origin. Both had empty validation stderr.

`rakt.nearby.steady_numbers` subtracts the earlier eye position in double
precision before filling the existing single-precision fields. The kernel
still computes in the same coordinate system and uses the same parameter
layout. The result measures software Vulkan parity for [#209](https://github.com/notakshayp/rakt/issues/209).

### Missing reflection normal

Run `blood run shadecheck.main --release -- mirror-missing-normal` beside
the moving plane control. Only the centre pixel's normal changes in the
second frame. Its depth still reprojects, yet no sample in the 5 × 5
neighbourhood has a compatible normal. Both implementations must discard
that history before dividing the colour sums by the sample count.

At 0 and 16,777,216 m, require 247 retained pixels instead of 248. Pixel
144 must be exactly (0.3828125, 0.19140625, 0.095703125) with age 1.
Check every colour channel and age on both frames for finite values and
require a maximum error of 0.00001. The shared suite checks both origins, the
original plane and the allocation and dispatch cleanup cases separately.

To reproduce [the mismatch](https://github.com/notakshayp/rakt/issues/564),
keep this runner and its CPU reference but take `engine/kernels.blood`
from [d6aae1b](https://github.com/notakshayp/rakt/blob/d6aae1bc39138c9d97d68557cc993974876cf5c3/engine/kernels.blood).
At each origin, the old shader kept 248 pixels and returned red 0.38671875
and age 2 at pixel 144. The corrected shader matched all pixels exactly
on llvmpipe with a clean validation layer.

### Check reflection history cleanup

In the exported SDK with Blood 0.0.19 and Vulkan validation enabled, run
the refusal fixture followed by the normal parity check.

```sh
VK_LAYER_DUPLICATE_MESSAGE_LIMIT=100 blood run shadecheck.main --release -- mirror-history-cleanup
blood run shadecheck.main --release -- mirror-history
```

The fixture refuses the fifth buffer in one run and supplies a zero-count
dispatch for the second history frame in another. The shared benchmark
requires both refusal flags and checks both streams for validation messages.
For the buffer leak control on [a100993](https://github.com/notakshayp/rakt/commit/a100993df311c15b6c0ba2ee6a14ca5a1259cc30),
copy the revised `shadecheck/main.blood` and `shadecheck/mirror_history.blood`
into the exported SDK. Move the deferred buffer releases back to the success
exit of `mirror_history_take`. Keep the device shutdown in scope so the
validation layer can report each live child.

| Validation-enabled llvmpipe | Cleanup on success | Cleanup on every exit |
| --- | ---: | ---: |
| Live buffers and allocations after allocation refusal | 8 | 0 |
| Live buffers and allocations after second-frame dispatch refusal | 10 | 0 |

In separate native Vulkan calls with the fifth memory allocation and the
second command begin refused, the original error messages and exit status 1
were preserved. At the original revision each run also left one device and
one instance open. The revised implementation releases both. The normal
two-origin parity report is byte-identical, including 248 retained pixels
and edge age 1 at each origin. Physical GPU timing remains open in
[#209](https://github.com/notakshayp/rakt/issues/209).

`rakt.kernels.bend` does the work of [`rakt.faces.change`](talking-faces.md) for a crowd that shares one mesh. `rakt.faces.mesh_rows` sorts the shapes by vertex for it, and `rakt.kernels.at_once` says how many members fit into one call.

| Three frames of talking heads, 21,441 vertices each | 1 | 32 | 256 |
| --- | ---: | ---: | ---: |
| Largest distance to the CPU, in millimetres | 0.00003 | 0.00004 | 0.00004 |
| Largest difference in movement since the frame before, in millimetres | 0.00004 | 0.00006 | 0.00006 |
| Distance when the expressions are left out, in millimetres | 5.6 | 5.6 | 5.6 |
| Calls and memory | 1, 3.1 MiB | 1, 33.5 MiB | 2, 253.4 MiB |
| Time on a software device with four cores, after the first frame | 0.8 to 1.0 ms | 4 to 10 ms | 30 to 50 ms |
| Time of the CPU version on one core | 0.3 to 0.4 ms | 9 to 10 ms | 70 to 74 ms |

256 full heads need far too much memory for a small machine. Use simpler meshes in the distance, as [#211](https://github.com/notakshayp/rakt/issues/211) asks.

`rakt.kernels.rebuild` does the work of [`rakt.upscale.add`](upscaling.md). `rakt.upscale.rows` checks each frame first and prepares it. The device keeps the past of the full picture. A frame counts as soon as it is prepared. If it does not reach the device, or the device fails, call `rakt.upscale.lost` and drop all that were prepared after it. `cut` forgets the past on both sides.

### A smaller history

Run `blood run shadecheck.main --release -- --pictures` in the exported consumer.
On Linux x86-64 with Blood 0.0.19 and llvmpipe (LLVM 19.1.7), the 145 frames
that reached the software device covered 16,756,480 output pixels. Each frame
has its own comparison against the CPU and the original 0.05% light limit.
The error sums absolute channel differences and divides by the sum of the
reference light. It is measured before conversion to a display picture.
The maxima below are rounded up to the last displayed digit.

| Largest error over each route | 320 × 180 moving, 23 frames | 320 × 180 still, 120 frames | 2560 × 1664, 2 frames |
| --- | ---: | ---: | ---: |
| Difference in light | 0.00951% | 0.01128% | 0.00586% |
| Largest single channel difference | 0.00370 | 0.00216 | 0.05884 |
| Pixels with difference above 0.02 in any one frame | 0 | 0 | 1 |
| Difference with motion omitted while history is valid | 1.59–2.59% | omitted control unused | 1.13% |
| Difference with motion omitted after cut or loss | 0.00532% | — | — |
| Difference in sample age | 0.351 | 2.470 | 0.514 |
| Difference in depth | 0 | 0 | 0 |
| Packed motion pairs different from the CPU half conversion | 0 | 0 | 0 |
| Changed motion pairs across all controls | 633,600 | — | 4,259,840 |
| Dispatch count and group layout | 1, 900 × 1 | 1, 900 × 1 | 1, 65,535 × 2 |
| All test buffers including the control | 4.0–4.5 MiB | 4.0 MiB | 292.61 MiB |

At 2560 × 1664 the two history buffers take **162.5 MiB instead of 292.5 MiB**.
Each output pixel takes five 32-bit words per frame. Lightness lies in [0,1]
and gets 17 bits. Sample age is nonnegative and needs only the 15 magnitude
bits of a half. The two signed color axes, usual brightness and its variance,
and both motion components use halves. Depth stays in single precision.
The device varies rounding by frame and pixel to preserve small changes over
time. Very dark gradients can lose details below one lightness step (1/131071).
Sample age can differ by nearly 2.5 in the still sequence. It affects blending,
so the check also bounds it at 3 there and 1 in moving views.

The memory counter uses the sizes requested from `vkAllocateMemory`, including
alignment. The check holds two history buffers, one control buffer, the
color list, two motion lists, sample positions and one block of seven
32-bit parameters. The first dispatch frees its 28-byte parameter block
before the control runs. The large view used 306,826,780 bytes in total.
This excludes host-side scene data and driver overhead.

For the edge case alone, run `blood run shadecheck.main --release -- history`.
Two newly revealed columns sit between older ones. A half-pixel movement
interpolates the weights 24, 1, 1 and 24 to −1.875. Adding a new sample
gave −0.875 on the CPU. Storing just the magnitude made that +0.875 on the
device. Both now discard the negative contribution before adding the sample.
The new weight is 1 on the moving edge and 2 on the adjacent still column.
The check also uses the two adjacent single-precision values just below and
at 2⁻²⁵. Only the second rounds to the smallest positive half.

```json
{"pixels":64,"age":1.0,"bad_age":0,"bad_motion":0,"moving":16,"parameters":28}
```

#### Port an existing `rebuild` dispatch

Regenerate the shader and its bindings together. The lists below are in
dispatch order, starting at zero. The first three inputs are unchanged.

| Layout | Read | Write |
| --- | --- | --- |
| Former | `colors`, `moves`, `falls`, `was_now`, `was_usual`, `was_depth` | `now`, `usual`, `depth` |
| Current | `colors`, `moves`, `falls`, `was` | `past` |

Replace the six old history lists with two separate unsigned 32-bit buffers,
each `wide × tall × 5` words. Discard the old history. Start a fresh build
or call `rakt.upscale.lost` so the next dispatch has `has_past = 0`. Bind
the previous buffer to `was` and the output to `past`. Swap them after each
successful dispatch. Use `rakt.upscale.unpacked` to read a five-word pixel.

Pass `Rows.numbers` in order. The former six parameters are `wide`, `tall`,
`small_wide`, `small_tall`, `most` and `has_past`. Append `frame`, an unsigned
32-bit rounding phase that wraps after 1023. Use the value from `rows`.
The parameter block grows from 24 to 28 bytes. Submit accepted frames once,
in order. After a lost dispatch call `lost` and drop later queued frames.

`rows` now requires `most` in [1, 1024], each motion component in
[−60,000, 60,000] and each RGB channel and depth in [0, 10³⁰]. All values
must be finite. Keep the output dimensions from `build` and provide exactly
`small_wide × small_tall` dots. A refused frame preserves history and the
rounding phase. Both CPU entry points also refuse a frame counter that
cannot be incremented.

The following are 1280 × 720 centre crops of frame 1 of the large route.
The camera and time are identical. The command writes all three under
`prism-results/shade/`. The [deliberately wrong version](evidence/history-no-motion.png)
zeros only motion. Look at the fine grid on the sign.

| CPU reference | Packed history, software Vulkan |
| --- | --- |
| ![CPU reference](evidence/history-reference.png) | ![Packed history](evidence/history-packed.png) |

### Release timings

The first target is a MacBook Air. Three isolated release runs at `03ae28f` used an AMD EPYC 9V45 Linux host with 16 GiB RAM, a four-CPU quota, Blood 0.0.19 and llvmpipe (LLVM 19.1.7). All 435 route frames and all three 8 × 8 edge checks matched the validation run on every field except timings. Build the exported SDK example and run the same executable three times, one at a time.

```sh
blood build shadecheck.main --release -o shadecheck-run
for n in 1 2 3; do ./shadecheck-run; done
```

| Route | Samples | Software Vulkan p50 / p95 / worst | One CPU core p50 / p95 / worst |
| --- | ---: | ---: | ---: |
| Moving | 69 | 6.25 / 11.17 / 100.88 ms | 9.11 / 15.44 / 18.18 ms |
| Still | 360 | 4.59 / 8.95 / 24.04 ms | 8.25 / 10.84 / 24.92 ms |
| 2560 × 1664 | 6 | 326.74 / 499.68 / 499.68 ms | 684.51 / 1680.57 / 1680.57 ms |

These nearest-rank percentiles include first frames. In each large pair, the second frame reads history. That frame took 342.47, 499.68 and 368.92 ms on software Vulkan. The CPU interval covers `add`. The device interval covers the calculation, excluding setup, readback and both controls. These timings describe a software test, with no claim of a live frame rate or measured MacBook Air performance.

### Lamps

In the exported SDK, run `blood run shadecheck.main --release -- shadow-tiles` with [Vulkan validation](linux-vulkan.md#what-you-need). Expect `ok` to be true, four market rows and no validation messages. Each row contains separate records for the lamp atlas (`shadow`), the four cascades (`sun`) and lighting.

1. The CPU selects at most twelve dirty slots per frame. The example warms four frames and rebuilds their final contents on the device. Use `rakt.lamps.shadow_tile` for each selected face and `sun_tile` for each ring. The same public calls work for an incremental update of a resident atlas.
2. Blood clips and projects triangles in double precision, relative to the light. It sorts the resulting triangles into 8 × 8 bins. Upload the corners as float4, then the bin offsets and triangle indices as unsigned words. The fourth list is the destination depth buffer. The five unsigned parameters are side, x offset, y offset, stride and whether the depth is perspective corrected.
3. Dispatch `rakt.lamps.shadow_kernel()` with one invocation per texel. Each invocation finds the nearest triangle or restores the clear depth. Sun depths are signed and linear. Local shadows interpolate inverse depth. The same shader serves all three tile sizes and the four 1,024 × 1,024 cascades. A tile accepts up to 8,192 input triangles and 262,144 bin entries. Route a refused packet to the CPU.
4. Bind both resulting depth buffers directly to `rakt.kernels.shine`. It computes [the lighting at each surface](lamps.md) from the short lamp list, local shadows and sun. CPU depth never initializes these buffers. The comparison reads them separately.

Measured with Blood 0.0.19 on Linux x86-64, Mesa llvmpipe with LLVM 19.1.7 and Khronos validation 1.4.309. The 256-lamp views include the moving cart at ticks 60 and 120.

| Market view | Local slots | Local triangle tests | Local depth outliers | Sun triangle tests | Sun depth outliers | Relative mean light error |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 lamp | 6 | 1,211,968 | 14 | 14,830,656 | 0 | 0.000158% |
| 32 | 48 | 5,237,056 | 66 | 14,830,656 | 0 | 0.000078% |
| 256 at 60 | 48 | 5,297,280 | 56 | 14,830,656 | 0 | 0.000041% |
| 256 at 120 | 48 | 5,283,264 | 56 | 15,387,776 | 0 | 0.000115% |

Each view compares all 4,194,304 texels of each depth buffer. Unused slots have a distinct guard value and selected slots start with a negative sentinel. Every guard must survive and every sentinel must be overwritten. A depth outlier differs by more than 0.0005 times the greater of one metre and the absolute reference depth. Single precision can change coverage at an edge. The limit is one outlier per 10,000 covered texels. No invalid depths or guard errors are allowed.

The suite allows 8,388,608 candidate tests and 18 MiB for the local atlas including scratch. The cascades allow 16,777,216 tests and 34 MiB including the retained atlas. Each slot or cascade takes one dispatch. Finally one lighting dispatch covers 230,400 pixels and uses at most 48 MiB. Its relative mean error must stay below 0.05%, with at most 100 pixels differing by more than a tenth of the mean. Taking each tile from its neighbour instead changed the light by 1.2% to 3.7%. The software run verifies the calculations. Hardware timing and the Metal comparison remain open in [#163](https://github.com/notakshayp/rakt/issues/163).

#### Local lamps at a large origin

Export the consumer as described in [Linux Vulkan](linux-vulkan.md#what-you-need) and use Blood 0.0.19. The control runs the earlier absolute packing on the same scene. Each run uses the existing `shine` kernel with Vulkan validation enabled.

```sh
blood run shadecheck.main --release -- lamp-origin absolute
blood run shadecheck.main --release -- lamp-origin
```

The CPU lit all 64 receiver pixels at each origin. At large origins, absolute single-precision data rounded away the small lamp-to-surface separation. The updated packing uses `rakt.lamps.lamp_rows_from` and `sun_rows_from` with the same origin as the receiver positions. It subtracts the origin in Blood before converting to device floats. Depth, directions, tile indices, shadow maps and the shader stay the same. The world-space packers remain available for consumers that use world-space positions throughout.

| Camera origin on llvmpipe | Absolute-packed pixels lit | Camera-relative pixels lit | Pixels outside the 0.00001 RGB tolerance, before → after |
| --- | ---: | ---: | ---: |
| 0 m | 64 | 64 | 0 → 0 |
| +16,777,216 m | 0 | 64 | 64 → 0 |
| −16,777,216 m | 0 | 64 | 64 → 0 |

The absolute control exited 1 with a maximum linear RGB channel error of 1.312264. The camera-relative run exited 0 with a maximum of 0.000000198. Each origin uses one dispatch and 18,756 bytes of buffers in both runs. Validation stderr was empty. This is a deterministic software-device lighting check for [#209](https://github.com/notakshayp/rakt/issues/209).

`rakt.kernels.lay_marks` does the work of [`rakt.decals.lay`](decals.md) for a list of surface points. `rakt.decals.rows` prepares the pool. Its pictures never change, so ask for them once.

| 10,000 marks in the yard, every pixel at 640 × 360 | From afar | Close, two moments |
| --- | ---: | ---: |
| Points, and those with marks | 150,610, 112,063 | 226,560 each, 150,577 and 147,712 |
| Mean difference in color, roughness and direction, at most | 0.0000002 | 0.0000003 |
| Pixels that differ by more than 0.02, or show another number of marks | 0 | 0 |
| Pixels with more than 16 marks, where the lowest are left out | 974 | 853 each |
| Difference in color when every mark is a tenth too wide | 0.010 | 0.012 |
| Calls and memory, at most 1 and 40 MiB in the check | 1, 21.4 MiB | 1, 29.2 MiB |
| Software device, four cores | 62.01 to 247.22 ms | 56.13 to 74.12 ms |
| CPU, one core | 88.56 to 99.77 ms | 106.01 to 186.42 ms |

These are the full ranges of three isolated release runs after the coverage fix in `5b63667`, on Linux x86-64 with an AMD EPYC 9V45 and llvmpipe (LLVM 19.1.7). Build the exported example with `blood build shadecheck.main --release -o shadecheck-run` and run `./shadecheck-run` three times. The first distant device call took 247.22 ms. The next two took 62.01 and 68.93 ms. The first close CPU measurement was 186.42 ms. These timings include the slow samples. They measure software execution only.

Use metres. A CPU pool needs a finite cell greater than 0.001. For upload, the largest cell is the largest finite single-precision number (3.4028234663852886 × 10³⁸). Both `rows` and `rakt.shade.pack` use `rakt.shade.fits_float` and accept that endpoint. A larger finite cell can still be used on the CPU. The CPU may store a centre up to 32,000 cells from zero per axis. Before any conversion, `rows` refuses a live centre or half size outside the finite single-precision range, even when the pictures are already on the device. It checks the picture values when packing them too. Removing an unsupported decal makes the pool eligible again. Half sizes outside 0.000001 to 10⁹ metres within that range contribute to `left_out` and have zero strength.

Keep receiver coordinates in the same finite range and near the local origin. A number that fits can still lose small offsets in single precision. Rebase large worlds before packing a pool and its points. The device guard for invalid points leaves the surface unchanged.

Pack each point's owner and kinds with `rakt.decals.receiver`. An owner above 65,535 has no decals. Cut to 32 bits it could pass for one that has, so `receiver` turns it into a number that never matches. The example checks this on the device: 32 marked points, each also with four owners whose low bits match and at five places that are not finite or too far out. The 32 show their marks and the other 288 come back exactly as they went in. Packed as their low 32 bits, 64 of them got marks of another owner.

The last check places 17 marks at one point. Both receivers take the newest 16. Only the second accepts the oldest mark. The CPU's exhaustive search, the cell search and the shader must all report 16 displayed on both receivers, with an omitted mark on the second alone. Testing the layer before testing coverage used to flag both. That also gave four false reports in the distant view above and eight in each close view.

## Half precision

`pack_two` stores two numbers in one `uint`, rounded to the nearest half with ties away from zero. `open_two` gets them back. For small values the shader compares the fractional part directly. Adding a half before rounding used to turn the single just below 2⁻²⁵ into a tie. Use `pack_loose` to vary the threshold over many blended frames.

## Large pictures

A device needs to accept no more than 65,535 groups in a row. With 64 calls each that is 4,194,240 pixels, fewer than a 13 inch MacBook Air shows (2560 × 1664), and half of 4K. All kernels here are `long`: `rakt.shade.spread` says how many groups to ask for across and down, and the body still sees one count in `id.x`. 4K takes two rows and 8K eight.

Memory in these tables is every buffer that the example holds at once, also the ones for the results that are wrong on purpose.

## Fog without temporal sampling

Pass `steady:false` to `rakt.haze.fog_frame_numbers` when filling the CPU reference with the same setting. The device samples each box at its centre and ignores any supplied previous view. `fog_numbers` still uses temporal sampling, including on the first frame after a cut.

Use Blood 0.0.19, the [standalone SDK export](metal-consumer.md#check-assets-before-opening-metal) and the [Linux Vulkan tools](linux-vulkan.md#what-you-need). From the exported consumer run:

```sh
status=0
blood run shadecheck.main --release -- fog-still legacy || status=$?
test "$status" -eq 1
blood run shadecheck.main --release -- fog-still
```

The first command uses the earlier packing path and exits 1. The second exits 0. Both run the same fog shader on an 8 × 8 × 8 grid. A narrow puff occupies one centred cell on frame 1. Frame 2 removes it while the prior device buffer is still present.

| Frame 1 | Earlier packing | Centred packing |
| --- | ---: | ---: |
| CPU thickness at the selected cell | 0.4 | 0.4 |
| Device thickness at the selected cell | 0 | 0.400000006 |
| Cell values over 0.00001 from the CPU | 4 | 0 |
| Largest ray-sum difference | 0.556210 | 0.00000000609 |

Frame 2 was clear on both sides with centred packing. The check used two dispatches and at most 39,972 bytes of buffer payload per frame. Both commands ran with Vulkan validation on llvmpipe (Mesa 25.0.7, LLVM 19.1.7) with empty stderr. This verifies software Vulkan parity for part of [#209](https://github.com/notakshayp/rakt/issues/209).

### Fog puffs at large world origins

In the exported consumer, keep the same camera-relative puff and clear frame
at world X = 0 and ±16,777,216 metres.

```sh
status=0
blood run shadecheck.main --release -- fog-origin absolute || status=$?
test "$status" -eq 1
blood run shadecheck.main --release -- fog-origin
```

The first command uses the absolute coordinates packed by
[31dec785](https://github.com/notakshayp/rakt/commit/31dec7859b52fd7c34a8e89ec6c754187b8aad9b).
The second subtracts the camera position in Blood before packing single
precision inputs. Both run the same shader and compare all 512 cells and
their ray sums with the CPU reference. On llvmpipe (LLVM 19.1.7), Vulkan
validation produced no stderr in either run.

| Puff frame | CPU fogged cells | Device cells before → after | Fields off by more than 0.00001 before → after | Largest ray-sum error before → after |
| --- | ---: | ---: | ---: | ---: |
| 0 m | 1 | 1 → 1 | 0 → 0 | 6.09 × 10⁻⁹ → 6.09 × 10⁻⁹ |
| +16,777,216 m | 1 | 4 → 1 | 12 → 0 | 0.612749 → 6.09 × 10⁻⁹ |
| −16,777,216 m | 1 | 4 → 1 | 12 → 0 | 0.612749 → 6.09 × 10⁻⁹ |

The clear frames had zero fogged cells and exact ray sums in both runs.
Each frame used two dispatches and at most 39,972 buffer bytes. This is a
software Vulkan correctness check for
[#209](https://github.com/notakshayp/rakt/issues/209).

For a new upload, use `fog_frame_numbers_from`, `puff_rows_from`,
`lamp_rows_from` and `sun_rows_from` with the same origin, typically the
current eye. The frame numbers move the previous eye and the ground height
into that coordinate system. The two frame buffers still store only light
and thickness. The existing functions without `_from` keep absolute
coordinates.

### Stationary fog error cleanup

In the exported SDK, with Blood 0.0.19 and the Vulkan validation layer, run:

```sh
VK_LAYER_DUPLICATE_MESSAGE_LIMIT=100 blood run shadecheck.main --release -- fog-still-cleanup
```

The native fixture refuses the last allocation of the frame list after
allocating the retained and partial frame buffers. It then runs the puff
pass and asks the ray-sum pass to dispatch zero rays. The report must contain
`"allocation_refused":true` and `"dispatch_refused":true`. Check both stdout
and stderr for Vulkan validation messages. The shared **Stationary fog error
cleanup on Vulkan** row checks both the JSON and the messages.

For the control on
[`6ef8f30`](https://github.com/notakshayp/rakt/commit/6ef8f30f3ef6ed391bf78a670bb1b4eaf23baeb0),
copy the revised `shadecheck/main.blood` and `shadecheck/fog_still.blood`
into a disposable export. In `still_fog`, move the deferred list release
back to the end of each frame and the deferred retained-buffer release
back to the success exit. Keep both refusal controls and rerun the command.

| Linux x86-64, llvmpipe (LLVM 19.1.7) | Success-only release | Release on exit |
| --- | ---: | ---: |
| Live buffers reported at shutdown | 23 | 0 |
| Live device memory allocations reported at shutdown | 23 | 0 |

Both runs reported the expected errors. The normal `fog-origin` report
matched byte for byte across all six frames. The controls measure resource
ownership on software Vulkan for [#209](https://github.com/notakshayp/rakt/issues/209).

### Disable contact shadows

Use Blood 0.0.19, the [standalone SDK export](metal-consumer.md#check-assets-before-opening-metal) and the [Linux Vulkan tools](linux-vulkan.md#what-you-need). From the exported consumer run:

```sh
blood run shadecheck.main --release -- contact-budget --pictures
```

The probe renders one gallery pose and sends its 320 × 180 depth and normals to the shared contact-shadow calculation. The CPU reference considers every pixel fully open when either budget is zero. The probe fills the result buffer with a sentinel before each dispatch so stale output cannot count as a pass.

For the baseline, copy only `shadecheck/main.blood` and `shadecheck/contact_budget.blood` into an export of [2a977e1](https://github.com/notakshayp/rakt/commit/2a977e18e24b57068b761bcf03a4ba90fcf9bd6e). Leave its engine sources in place and run the same command. On Linux x86-64 with llvmpipe (LLVM 19.1.7), the old run exited 1 and the updated run exited 0. Both validation streams were clean.

| Budget | CPU/GPU differences before | After | Worst absolute error before | After |
| --- | ---: | ---: | ---: | ---: |
| 2 cuts, 6 steps | 0 | 0 | 0.00252641 | 0.00252641 |
| 0 cuts, 6 steps | 57,600 | 0 | 1.0 | 0 |
| 2 cuts, 0 steps | 24,209 | 0 | 0.0000396967 | 0 |

The enabled row counts differences above 0.01. Both disabled rows require exact agreement. Each budget took one dispatch and 1,152,064 buffer bytes before and after the change. The enabled mask was byte-identical.

| Enabled control | Zero cuts before | Zero cuts after |
| --- | --- | --- |
| ![Contact shadow mask with two cuts and six steps](evidence/contact-budget-enabled.png) | ![Black mask with zero cuts before the fix](evidence/contact-budget-before.png) | ![Fully open white mask with zero cuts after the fix](evidence/contact-budget-after.png) |

These are actual software Vulkan diagnostic masks saved under `prism-results/shade`. White means fully open. The shared **Contact shadow budgets on Vulkan** row verifies the three budgets without writing pictures. [#209](https://github.com/notakshayp/rakt/issues/209) tracks the remaining shader checks. Foreground Metal capture and timing remain open.

### Bound contact smoothing

From the same exported SDK with Blood 0.0.19 and Vulkan validation enabled, run:

```sh
blood run shadecheck.main --release -- smooth-bounds --pictures
```

The native probe sends the same 320 × 180 gallery pose through scalar and color smoothing. Supported reach is 1 through 8 pixels with an alignment threshold below 1. Both shaders copy the input at reach 0, above reach 8, or at an alignment threshold of 1 or higher, matching the CPU behavior.

To reproduce the baseline, copy only `shadecheck/main.blood` and `shadecheck/smooth_bounds.blood` into an SDK export of [694487f](https://github.com/notakshayp/rakt/commit/694487f2178bab92f914ca64e43bb573e6124530). Use that revision’s engine and run the same command. On Linux x86-64 with llvmpipe (LLVM 19.1.7), the baseline exited 1 and the fixed run exited 0. Both validation stderr logs were empty.

| Setting | Scalar before → after | Color before → after |
| --- | ---: | ---: |
| Reach 8, pixels outside 0.01 | 0 → 0 | 0 → 0 |
| Reach 9, pixels outside 0.000001 | 50,782 → 0 | 50,791 → 0 |
| Reach 0, pixels outside 0.000001 | 0 → 0 | 0 → 0 |
| Alignment 1, nonfinite channels | 97 → 0 | 388 → 0 |

The supported reach-8 mask matched byte for byte between builds. Scalar used 1,382,452 bytes and color used 2,764,852 bytes, including bindings and parameters. Each result took one dispatch. The **Contact smoothing bounds on Vulkan** benchmark checks these settings without writing images.

| Reach 9 before | Reach 9 after |
| --- | --- |
| ![Software Vulkan smoothing outside the supported reach](evidence/smooth-bound-before.png) | ![Software Vulkan matches the CPU pass-through mask](evidence/smooth-bound-after.png) |

The two masks are actual software Vulkan readbacks. Foreground Metal capture and timing remain open for [#209](https://github.com/notakshayp/rakt/issues/209).

### Fog from a simulation grid

The existing `fog` pass keeps its bindings. A consumer with a `Medium.cells`
volume can opt into `rakt.kernels.fog_cells`. Use `rakt.haze.fog_cells_from`
with the same origin as the puff, lamp and sun rows. Bind the returned
`density` after the fog output buffer. It has a seven-float header followed
by the grid in x-fastest order. Reuse `numbers` as-is with `fog_sum`. The grid
upload refuses invalid dimensions, a nonfinite or unusable spacing, missing or
nonfinite densities and grids above 4,000,000 cells.

Export the [standalone SDK](metal-consumer.md#check-assets-before-opening-metal)
with Blood 0.0.19 and the [Linux Vulkan tools](linux-vulkan.md#what-you-need).
Run these commands in the export. The first deliberately exits 1 and the
second exits 0.

```sh
blood run shadecheck.main --release -- fog-cells legacy
blood run shadecheck.main --release -- fog-cells
```

The `legacy` command uses the same fixture and the unchanged layout that
[555ff6e](https://github.com/notakshayp/rakt/commit/555ff6e95f24064094131f520579baa92fbcf4e4)
refuses. Its CPU path still finds four fogged view boxes. The second command
binds a 2 × 2 × 2 simulation grid and then clears its density. The same setup
runs at zero and both ±16,777,216 m origins with Vulkan validation enabled.

| Observed on Linux x86-64 with llvmpipe (LLVM 19.1.7) | Legacy | With the density buffer |
| --- | ---: | ---: |
| Fogged boxes on CPU, per smoke frame | 4 | 4 |
| Fogged boxes on device, per smoke frame | No dispatch | 4 |
| Glow and ray-sum fields outside 0.00001 | No readback | 0 across six frames |
| Largest field difference, rounded up | No readback | 0.000000106 |
| Density buffer / total resident fixture bytes | No upload | 60 / 40,000 B |
| Dispatches per frame | 0 | 2 |

The check compares all four fields in each of 512 boxes and all 64 cumulative
rays at every depth in each frame.
Clear controls matched exactly and validation produced no stderr. The
**Simulation fog on Vulkan** benchmark checks the same case. These are
software Vulkan results. Metal and physical GPU timing remain open in
[#209](https://github.com/notakshayp/rakt/issues/209).

### Check fog cleanup on a failed pass

From the same exported SDK with Blood 0.0.19 and Vulkan validation, run

```sh
VK_LAYER_DUPLICATE_MESSAGE_LIMIT=100 blood run shadecheck.main --release -- fog-cells-cleanup
```

The first control refuses the last allocation after creating 12 mapped
buffers. The second completes the fog dispatch, then passes zero rays to
the ray-sum dispatch. Both must refuse for the expected reason and shut down
the software device without Vulkan validation messages. Check stdout and
stderr. The JSON summary reports both expected refusals separately.

For the control on [3ddcdc6](https://github.com/notakshayp/rakt/commit/3ddcdc60fab9ec6b2ad376737e2f5971dfe5611d),
copy the revised shadecheck files into a disposable export. Restore the
original body of `once` and move the deferred buffer-release loop in
`fog_cells_case` back to the success exit. Keep the new refusal controls.

| Validation reports on llvmpipe | Success-only cleanup | Cleanup on exit |
| --- | ---: | ---: |
| Last allocation refused | 24 | 0 |
| Ray-sum dispatch refused | 30 | 0 |

The first case left 12 buffers and their device allocations live. The second
left 14 buffers, 14 device allocations, one pipeline and one shader module
live. The regular six-frame `fog-cells` receipt is byte-identical after
the fix. The shared **Simulation fog error cleanup on Vulkan** row checks
both failure responses and refuses validation messages on either stream.
The failure controls exercise resource ownership on software Vulkan.
[Issue #209](https://github.com/notakshayp/rakt/issues/209)

## Limits

- Only contact shadows, their smoothing, reflections, fog, bounced light, bending characters, upscaling, lamps with their shadows, draw-list frustum selection and compaction, and decals are written this way so far. The original `fog` pass refuses simulation grids. Use `fog_cells` to supply one.
- The Vulkan device was a software one. No time on graphics hardware is known.
- The HLSL text compiles with `glslangValidator`. Microsoft's compiler has not seen it, and it has not run.
- Lists only. Pictures, samplers, counters and shared memory within a group are missing.
- [Indexed drawing and ordered adjustments](render-list.md) share projection, fragment color and compute bodies. The separate live scene path still has platform-specific bindings.
