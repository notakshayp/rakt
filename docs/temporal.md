# Temporal anti-aliasing

The [Metal renderer](../platform/scene.blood) reconstructs a scene at output resolution with motion, depth and surface IDs from a game shader. It keeps a pair of history buffers for each camera. The [CPU reference](#portable-reference) below compares two earlier filters independently.

## Measured GPU results

[Compare the moving fence](evidence/temporal-metal.mp4) · [Raw Metal report](evidence/temporal-metal.json) · [Tested code](https://github.com/notakshayp/rakt/commit/c7406f261ffabfff3b52228e72b49ba2d5b06a72)

The clip shows slow motion above fast motion. The three columns show native sampling, full-size temporal filtering and 75% temporal reconstruction. It plays all 56 frames at 12 fps with nearest-neighbor enlargement. These are the original fast-pan captures from frame 25.

| Native | Temporal | Temporal at 75% |
| --- | --- | --- |
| ![Center-sampled fence](evidence/fence-0.png) | ![Resolved fence](evidence/fence-2.png) | ![Upscaled fence](evidence/fence-4.png) |

The Metal checks on Apple Silicon used Blood 0.0.19. Error and shimmer use the same 64-sample CPU reference and [scoring method](#cpu-results) as the earlier experiment. Each row includes GPU timestamps for all 48 frames after eight warm-up frames. Times include sampling, resolution and output conversion on the GPU. PNG encoding, CPU readback and presentation are outside these measurements.

| Speed | Input | Filter | Steady error | Pan error | Shimmer | GPU median / p95, µs |
| --- | --- | --- | ---: | ---: | ---: | ---: |
| Slow | 64 × 48 | Native | 45,159 | 43,255 | 15,602 | 28 / 873 |
| Slow | 64 × 48 | Spatial | 9,442 | 4,627 | 10,524 | 40 / 409 |
| Slow | 64 × 48 | Temporal | 10,663 | 5,331 | 9,022 | 55 / 1,054 |
| Slow | 48 × 36 | Spatial | 26,881 | 26,891 | 13,099 | 42 / 1,036 |
| Slow | 48 × 36 | Temporal | 24,560 | 26,696 | 11,979 | 35 / 470 |
| Fast | 64 × 48 | Native | 43,563 | 32,760 | 62,111 | 33 / 374 |
| Fast | 64 × 48 | Spatial | 9,157 | 8,145 | 13,877 | 24 / 244 |
| Fast | 64 × 48 | Temporal | 10,205 | 8,441 | 13,510 | 27 / 272 |
| Fast | 48 × 36 | Spatial | 25,447 | 22,828 | 34,995 | 23 / 174 |
| Fast | 48 × 36 | Temporal | 25,105 | 22,708 | 33,759 | 25 / 270 |

All ten routes recorded zero errors above 0.1 on newly uncovered wall pixels. Each slow route examined 2,914 such pixels and each fast route examined 11,496. An earlier bilinear upscale had 3,865 failures on the fast temporal route. Preserving individual coverage samples until the output pixel is known removed those failures.

At full size, four spatial taps account for most of the improvement over one centered sample. Enabling history lowered shimmer by another 14% in slow motion and 3% in fast motion, with slightly higher error in individual frames. At 75% input, fine vertical posts can still look uneven under enlargement. The scales have different shading budgets. Timing varies widely on small images. Use the full game to measure performance.

## Reproduce the GPU check

Run `blood run rakt.bench -- --metal` on an Apple Silicon desktop. The **Temporal fence on Metal** row checks a 56-frame moving fence at two speeds, with an abrupt four-frame pan. To run just that test, use the [standalone SDK instructions](visibility.md) through `cd "$root"`, then run the commands below.

```sh
bundle=TemporalCheck.app
mkdir -p "$bundle/Contents/MacOS" "$bundle/Contents/Resources"
cp prism/Info.plist "$bundle/Contents/"
cp kit/engine/temporal.metal prism/fence.metal "$bundle/Contents/Resources/"
echo yes > "$bundle/Contents/Resources/temporal-check.txt"
blood build prism.main -o "$bundle/Contents/MacOS/prism"
codesign --force --sign - "$bundle"
codesign --verify --strict "$bundle"
open -n -W "$bundle"
cat prism-results/temporal.json
```

[Prism's test](../examples/consumer/prism/temporal_gpu.blood) exports diagnostic PNGs from 64 × 48 captures. The `slow` and `fast` JSON arrays use this order.

| Index | Input | Output | Shading per input pixel | Motion history |
| ---: | --- | --- | --- | --- |
| 0 | 64 × 48 | 64 × 48 | One centered sample | Off |
| 1 | 64 × 48 | 64 × 48 | Four rotated taps | Off |
| 2 | 64 × 48 | 64 × 48 | Four rotated taps | On |
| 3 | 48 × 36 | 64 × 48 | Four rotated taps | Off |
| 4 | 48 × 36 | 64 × 48 | Four rotated taps | On |

For example, compare `fast-0-25.png`, `fast-2-25.png` and `fast-4-25.png` at the same instant during the pan. The diagnostic PNGs store linear light directly. The test also presents 56 live frames at 320 × 180 from 240 × 135, without reading them back.

## Public renderer contract

1. Create a `rakt.mac.Temporal` per view and defer `rakt.mac.close_temporal`. In a Cocoa pool on the main thread, call `open_temporal` with the [engine shader](../engine/temporal.metal) and a trusted [game shader](../examples/consumer/prism/fence.metal). These two source files form a single Metal library. The renderer owns its queue and all targets. Call `temporal_window` once for live display.
2. The game implements `gameSample(float2 pixel, constant float4 *scene)`. Its position is in output pixels, with the top-left pixel centered at (0.5, 0.5). Return linear RGB, positive forward depth in metres, unjittered motion in output pixels, expected previous depth, a positive integral surface ID up to 2,048, and opacity. Motion is the current position minus the previous position. Set previous depth to zero for invalid motion.
3. Supply one or more float4s as a `std.bytes.Bytes` block, in the layout expected by the game. Use a [`rakt.temporal.Pass`](../engine/temporal_pass.blood) for the frame index, sizes and cut flag. The optional `native` and `spatial_only` controls disable reuse. Call `draw_temporal` with the final argument set to true to present or false to capture. Both advance the chain. Each submission waits for completion.
4. Read `layout` for the frame index, both sizes, jitter in internal pixels, tap count, reset flag and texture payload bytes. The two sizes must have the same aspect ratio, with each side between 1 and 4,096. Internal size cannot exceed output size. A capture additionally returns top-down `0xAARRGGBB` words with confidence in the high byte. Divide that byte by 255. A fresh pixel carries 1/8 confidence, subject to byte quantization.

The shader evaluates four spatial taps at internal resolution, with a small shared Halton shift. It stores the samples separately in a 2 × 2 tile. For each output pixel it gathers only taps inside the pixel footprint, then averages their light. If no tap lands there it uses the closest one. The nearest contributing surface supplies depth and velocity. Any transparent tap marks the pixel reactive. Each output pixel traces motion to the previous frame and rejects history outside the view, on a changed surface, depth mismatch over 5%, transparent input or invalid motion. Accepted history taps are renormalized. The previous color is limited to a difference of 0.075 per channel at low speed, decreasing to 0.025 at half a pixel per frame. The history share also decreases as speed rises. Confidence saturates after eight frames.

A cut, gap, size change or mode switch resets the chain. The 12-frame diagnostic also probes a newly uncovered surface, invalid velocity and offscreen motion. Each check reads the resulting confidence on every pixel. The renderer stores one pair of RGBA16Float images for the internal samples and two pairs at the output size. At a 1,440 × 810 input and 1,920 × 1,080 output this requires 141,004,800 bytes before the destination and driver overhead. A resize acquires replacements before releasing the old textures.

This is a procedural full-screen scene interface. An indexed game would need a material pass supplying equivalent inputs. The test exercises the horizontal motion of thin surfaces at known depth. It does not measure animated characters, changing specular highlights or realistic full-screen workload costs.

## Portable reference

A post thinner than a pixel flickers when one sample decides the whole pixel. [Rakt's CPU reference](../engine/temporal.blood) compares two ways to reuse jittered samples. `reconstruct` follows motion back through raw frames. `resolve` keeps one filtered image with per-pixel diagnostics.

**The raw window reduced error at all three speeds.** On the fast fence it cut shimmer by 31% against native sampling and left trails on 164 of 11,496 newly exposed wall pixels. The slow run still shimmered 29% more than native. This is a same-size CPU experiment for [#27](https://github.com/notakshayp/rakt/issues/27).

### Reproduce

Run `blood run rakt.bench` for the shared check. To inspect the JSON directly, export the [separate consumer workspace](visibility.md) from the current commit with Blood 0.0.19, then run these there.

```sh
blood test -k "temporal"
blood run prism.temporal
```

The [fixture](../examples/consumer/prism/temporal.blood) prints one JSON object and exits 0. Expect `"ok":true`, 56 frames and 3,072 pixels, with `still`, `slow` and `fast` results.

### The scene

A 64 × 48 view looks through a fence at 4 m to a painted wall at 12 m. Posts are 0.75 pixels wide and rails 0.6 pixels high. One solid panel and one pane of tinted glass repeat every 63 pixels. The camera pans 7.4 pixels a frame in frames 24–27, without a cut flag. The reference averages 64 samples in each pixel at the same instant.

| Run | Fence, pixels a frame | Wall |
| --- | ---: | ---: |
| Still | 0 | 0 |
| Slow | 0.058 | 0.012 |
| Fast | 0.58 | 0.12 |

### CPU results

Error and shimmer are millionths of linear light. Lower is better. **Native** takes one centred sample. **Window** uses up to 16 raw frames. **Recursive** uses the default `resolve` policy. **Exact taps** limits each history read to its own surface and depth. **No hold** and **no clamp or hold** disable individual steps of the recursive filter. **Blind** blends in place without motion or rejection.

| Measure | Run | Native | Window | Recursive | Exact taps | No hold | No clamp or hold | Blind |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Error before the pan | Still | 26021 | 4979 | 5527 | 33599 | 30592 | 17946 | **2902** |
|  | Slow | 44576 | **15703** | 41257 | 53539 | 42710 | 38938 | 49930 |
|  | Fast | 42935 | **26754** | 53436 | 61603 | 49422 | 63088 | 139094 |
| Error during the pan | Still | 48508 | **23855** | 41530 | 55392 | 40954 | 40327 | 211019 |
|  | Slow | 42589 | **25305** | 58543 | 57036 | 53112 | 51943 | 217060 |
|  | Fast | 32078 | **26826** | 52974 | 49092 | 61315 | 81918 | 187779 |
| Error in the next 8 frames | Still | 57669 | **17520** | 22287 | 70341 | 42588 | 37014 | 160953 |
|  | Slow | 45899 | **19662** | 39776 | 63611 | 34179 | 37183 | 153078 |
|  | Fast | 41535 | **26154** | 42590 | 53272 | 49354 | 71586 | 140036 |
| Shimmer | Still | **0** | 8927 | 10203 | 79491 | 50264 | 30914 | 5568 |
|  | Slow | 15399 | 19795 | 14745 | 81961 | 44177 | 30927 | **11058** |
|  | Fast | 60462 | **41938** | 58489 | 75921 | 66391 | 57598 | 59983 |
| Ghost pixels | Still, of 1,866 | **0** | **0** | 339 | **0** | 323 | 345 | 1561 |
|  | Slow, of 2,914 | **0** | **0** | 1302 | **0** | 687 | 741 | 2223 |
|  | Fast, of 11,496 | **0** | 164 | 4540 | 102 | 2630 | 5915 | 6699 |

Shimmer is the mean frame-to-frame change that the reference does not show. A ghost pixel is wall that was uncovered in this frame and misses the reference by more than 0.1. Next to a thin post this counts blur as well as old light.

| Default policy, fast run | Pixels | Kept | of which clamped | Glass | Offscreen | Disoccluded |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Frames 8–23 | 49152 | 44719 | 5925 | 2807 | 153 | 1473 |
| Pan, frames 24–27 | 12288 | 10110 | 1502 | 706 | 1362 | 110 |

#### Using the raw window

```blood
// frames contains the latest exposures in chronological order.
let .Some(image) = rakt.temporal.reconstruct(frames,16) else { return }
```

Set each frame's `offset` to the actual jitter used by the camera. The result holds linear RGB values and the number of contributing exposures at each pixel. Divide that count by the window limit to inspect confidence. Drop old inputs to control storage. At 1920 × 1080, even just three f64 colour channels for 16 raw frames take about 760 MiB, before depth, motion and surface data.

The filter walks from the current pixel centre back along the foreground velocity. At each exposure it subtracts that frame's jitter only when choosing the sample. It keeps the fractional position for the next step. This avoids filtering an already blurred image. An edge can bridge one missed post. If the moving foreground uncovers the same background along the wrong path, the filter uses the current background colour for that tap. It stops at a cut, size change, missing motion, transparent source or incompatible surface. The neighbourhood test can still admit another surface's colour at an edge.

#### Using the recursive filter

```blood
let at = rakt.temporal.jitter(frame,16)
// Render every pixel at its centre plus at, then fill one Sample for each.
let .Some(next) = rakt.temporal.resolve(input,history,.{}) else { return }
history = move next.history
```

Both paths use the same sample convention.

1. For `resolve`, start with `rakt.temporal.no_history()`. `history.pixels[i].color` is the resolved image.
2. Give each `Sample` linear light, positive camera depth and a surface ID. Do not pass display-encoded colour.
3. `motion_x` and `motion_y` are how far the surface moved in pixels since the last frame, without jitter. `previous_m` is that point's depth in the last camera. Set `motion_valid` to false when either is unknown.
4. Set `opacity` below 1 for glass, particles and foliage blends. Such pixels always show the current sample.
5. Set `cut` on the first frame after a camera cut or seek. A new size resets history by itself.

`confidence` runs from `1/max_frames` for a fresh pixel to 1. `outcomes` gives each pixel's reason and `tally` counts them.

| Outcome | Meaning |
| --- | --- |
| `Reused`, `Clamped` | History was kept. Clamped history fell outside the nearby colours, was limited to them and lost half its weight. |
| `Empty`, `Cut`, `Resized` | The whole frame starts again. |
| `Transparent` | The current sample is not opaque. |
| `BadMotion` | Motion is marked invalid, or motion or previous depth is not usable. |
| `Offscreen` | The surface came from outside the last frame. |
| `Disoccluded` | No nearby history has this surface ID within 5% of the expected depth, or the source pixel was transparent. |

`resolve` returns `.None` for mismatched sizes, a zero frame limit, a negative tolerance, or colour, depth or opacity outside its range. It does not change its inputs. Pass back only histories that it returned.

### How the recursive filter decides

- The nearest opaque sample in each 3 × 3 block supplies the motion, so an edge moves with the object in front.
- Identity is also searched in a 3 × 3 block, because jitter often misses a thin post's own pixel.
- `exact_surface:true` requires a direct surface and depth match for each tap and skips motion dilation and hold. It reduced fast-run ghosts from 4,540 to 102, but raised shimmer from 58,489 to 75,921.
- `hold` covers a frame in which every nearby sample misses the post. It adds the post's last relative motion to the current motion for one frame, so a pan does not break it. A second miss ends it.

### CPU limits

- The fixture moves horizontally at constant depth. Unit tests cover changing depth, cuts, resizes and invalid motion. Rotation, foliage, animated shading and specular highlights are untested.
- Shadows and reflections that move over a still surface have no motion of their own. The recursive colour clamp limits their trails. The raw window may retain them until samples age out.
- Glass and particles get no anti-aliasing.
- Two objects that share a surface ID and depth cannot be told apart.
- This is written for clarity. Both paths search 3 × 3 blocks. Throughput was not measured.
- Recorded on one Apple Silicon Mac. The test checks relationships rather than exact numbers, so small floating-point differences on other platforms do not fail it.
