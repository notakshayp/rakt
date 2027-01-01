# Layered materials

## Targets set before implementation

Start with a MacBook Air. The existing plain route calls `rakt.surface.shade` directly. It must add **zero** branches, texture samples, allocations and extra shading calls. Keep that entry point, its input layout and its callers unchanged. A game opts into the new calculation when it authors a finish. Changing the picture quality must never change contact, simulation, saves or gameplay.

For a game that stores both types of draw as finishes, select the plain route once when a draw is built or edited. Require one unlayered sample and no active extension. Reject invalid data even in an unused field. After selection, require the original shader, the same bytes in every RGB component and zero new allocations or buffer copies. Count selection time separately and show both shading times on the same inputs, alternating the order over 64 pairs of 512 samples after eight warm-ups. Report p50 and p95 and flag any median slowdown above 5% for investigation on an idle machine. The five percent diagnostic allows for measurement noise. It does not relax the zero extra shader work requirement. A distinct control must show that the physically based finish still gives a different result.

| Visual quality | Maximum overlays above a base | Maximum texture samples across the stack |
| --- | ---: | ---: |
| Economy | 1 | 4 |
| Air | 2 | 8 |
| Studio | 4 | 16 |

One sample means one logical filtered map read, including each sampled mask. A packed map is one read. These are admission limits, independent of the atlas filter's internal taps. The game declares reads before sampling. Refuse an oversize request, invalid data even under a zero mask, or a non-finite input. To reduce quality, submit a cheaper recipe explicitly. Start by dropping upper overlays and use constants in place of extra maps. Preparation and light evaluation must allocate no heap storage.

For **each** of 20 materials, require a mean absolute error of **at most 0.02** in scene-linear RGB against a separately sampled path trace. Render a 32 × 32 orthographic swatch and count every channel of every covered pixel once. Do not dilute the error with the background or apply exposure, clipping, tone mapping or gamma before measurement. The candidate integrates incident light directions. The independent reference samples scattering paths toward a studio environment or through glass to a lit backdrop. Turning off the studio lights must miss the same threshold on every swatch. Test individual features separately and check reflected plus transmitted energy under white illumination, excluding deliberate emission.

Report the CPU cost per feature against a plain sample, the number of paths and pixels, quality limits and allocations. Distinguish an offline demonstration from game performance. See [the shared shader comparison](#compare-with-the-cpu-and-traced-paths) for device evidence and its limits.

## Use a finish

[Model and limits](../engine/finish.blood) · [Direct light](../engine/finish_light.blood) · [Path sampling](../engine/finish_path.blood) · [Independent example](../examples/consumer/finishcheck) · [Shared check](../bench/finish.blood)

1. Keep plain assets on the existing [surface route](surfaces.md). For a finish use a checked `rakt.surface.Sample` from `plain`, `sample` or an opaque lit [mapped glTF material](models.md#sample-an-imported-material). Inputs and outputs use scene-linear RGB. All vectors must be in the same frame. The eye and the source point out from the surface.
2. Before sampling maps, call `rakt.finish.plan(.Air,[3,1,4])` for a three-read base and two overlays with one and four reads. Supply the resulting plan, three finishes, two masks and an eye to `stack`. Mask zero leaves the stack below intact. Mask one covers it. For masks 0.5 and 0.25 the three contributions are 0.375, 0.375 and 0.25. Each `part` already carries its share. Skip absent parts. For one unlayered finish `prepare` directly returns a hit.
3. Sum `light(hit,source,radiance)` per visible lamp. The RGB argument includes the light's solid angle. Use `environment` for ambient contributions that should receive occlusion. This lets a point, spot or sun use the same finish by supplying the direction and power from `rakt.lighting.incident` after visibility. A rejected input returns `None`. A lamp behind an opaque face returns zero.
4. For transmission, call `transit` once per hit. Trace from the hit plus `offset_m` along `direction` for the through color. The uncovered part looks along the original ray. Add `leaving(hit,through,behind)` once even in darkness. It includes the weighted transmission, uncovered background and emission. Tone map after adding the light from all parts.
5. For a CPU path reference, call `walker` with the same material and eye. Pass two uniform coordinates in [0, 1) to `bounce`. Average the RGB weights times incoming radiance within each branch, including paths with zero weight. Sum those averages. Apply occlusion to indirect reflection only. Add emission times alpha and uncovered background once. The transmission branch is deterministic. See [the studio](../examples/consumer/finishcheck/studio.blood).

| Input | Units and accepted range | Additional work and fallback |
| --- | --- | --- |
| Sample albedo, metalness, occlusion, alpha | Linear fractions 0–1 | Alpha is coverage. Use opaque paint at 1. |
| Roughness for the base, coat and flakes | Perceptual width 0.05–1 | Width is squared for GGX, a distribution of microscopic mirror facets. |
| Normal, eye, source | Vector length 0.000001–1,000,000 | Normalize once per hit or light. Require normalized eye dot normal at least 0.000001. |
| Coat | 0–1 | One more reflection lobe. Set to 0 for uncoated paint. |
| Sheen and sheen color | Strength and RGB 0–1 | A grazing tint sharing the diffuse direction. Set strength to 0 for matte cloth. |
| Anisotropy and tangent | Stretch 0–1. Active tangent follows the normal's length bounds and must project to length at least 0.000001 after normalization. | Construct tangent axes and stretch the highlight. Zero uses circular highlights. |
| Flakes and flake color | Coverage and RGB 0–1 | A second metallic width. Supply coverage in object coordinates. Zero skips this lobe. |
| Transmission and index of refraction | 0–1 and 1–3 | At zero transmission no through ray is needed. A metal transmits nothing. |
| Thickness and RGB absorption | 0–10 m and 0–10,000 per metre | At zero thickness use a thin sheet. Otherwise bend at entry and attenuate along the oblique path inside a parallel slab. |
| Light, emission and background | Linear RGB 0–65,504 | Add glow once per hit. Use zero for an unlit emitter. |
| Masks | Bottom to top, 0–1 | Each visible material gets its own response. A hidden one is validated and skipped for lighting. |

The [stand-alone tests](../examples/consumer/finishcheck/swatch_test.blood) import a glTF metallic-roughness material with emission. They pass its mapped sample through a coated, brushed finish under a sun, a point source and a spotlight. The existing loader reads the base factors. The game supplies the finish.

### Keep a plain draw on the existing shader

A game may store both plain and layered draws using `rakt.finish.Material`. To preserve an older image, explicitly select the existing shader while building the draw. Keep the returned `rakt.surface.Sample` until one of its properties changes. An edited texture sample also needs a fresh selection. Games already using `surface.shade` directly need no conversion.

```blood
priv fn paint_views(material:rakt.finish.Material,lights:[rakt.surface.Light],
                    mut colors:[rakt.spatial.Point]) -> bool {
    if colors.len() != lights.len() { return false }
    let p = rakt.finish.plan(.Air,[0]) ?? return false
    let sample = rakt.finish.plain_sample(p,material) ?? return false
    for i in 0..lights.len() {
        colors[i] = rakt.surface.shade(sample,lights[i]) ?? return false
    }
    true
}
```

Here each light describes a separate view and illumination. The ordinary shader already includes emission, coverage and ambient light, so avoid adding those terms repeatedly when combining lamps.

The selector requires one draw, no overlays, a refractive index of 1.5 and zero coat, sheen, anisotropy, flakes, transmission and thickness. Alpha, emission, occlusion, albedo, roughness and metalness stay in the original sample. All unused values must still be valid. The shared normal length range is 0.00001 to 1,000,000. The old shader performs its usual normalization. Selection preserves the exact components, including signed zero.

A failed selection means the draw cannot use this route. A game can submit the full material to `prepare` or the entire stack to `stack`, handling any errors there. Never drop an unsupported feature or hidden layer silently. An author asking for the physical base still gets its separate energy split and visibility function even when all feature weights are zero. The plain route is an explicit image compatibility choice.

The model first gives part of the available energy to clear coat, then sheen and flakes. It divides what remains among metallic reflection, dielectric reflection, diffuse color and transmission. Each reflected term uses the smaller share at the two ends of the path to preserve reciprocity. Diffuse integrates a normalized cosine. Each GGX reflection integrates at most one because it corresponds to drawing a visible facet, rejecting underside rays and applying a masking factor between zero and one. Absorption, tint and coverage can only decrease a contribution. The layers form a weighted average. Emission is a separate source.

### Grazing rays through a pane

For an index of refraction `n` and an eye cosine `v`, the distance
inside the slab is its thickness times `n / sqrt((n−1)(n+1) + v²)`.
The factored form keeps the small normal component when a ray skims a
pane whose index almost matches the surrounding medium.

Run `blood test --engine native --release -k 'material finish keeps nearly'`
at the repository root. The test uses a 2.5 mm pane with index
1.000000000001 and the eye direction (1, 0, 0.0000011). This is a
numerical stress case. On Linux x86-64 the old exit point missed the
independent path reference by 65.419 mm. The updated calculation
agreed within one micrometre and the attenuated red weight matched
within a relative error of 0.00000001.

### Clear boundaries

A weak boundary should transmit most of the light even when the ray is nearly parallel to it. The fifth-power approximation alone can darken a clear pane. For normal reflectance up to 1%, the CPU model averages the two Fresnel reflectances for unpolarized light. The independent path calculation uses transmitted power. From 1% to 2% normal reflectance a smooth blend returns both to the existing approximation. Ordinary glass at index 1.5 has 4% normal reflectance and stays on the fast path.

Run `blood test --engine native --release -k 'material finish preserves light'`. For white, uncoated panes without absorption, the expected fraction through two parallel faces is the square of the single-face transmission. These values exclude internal bounces.

| Index | View cosine | Previous | Expected and measured |
| ---: | ---: | ---: | ---: |
| 1.0001 | 0.10 | 16.770% | 99.995% |
| 1.02 | 0.25 | 58.159% | 97.388% |
| 1.10 | 0.10 | 16.694% | 37.913% |
| 1.20 | 0.60 | 96.350% | 96.127% |

The tests check both a sheet and a 2.5 mm pane within 0.000000001 absolute error, plus continuity at the blend boundaries. These are double-precision optical checks. The shared shader uses the same weak-interface transition in single precision.

## Reproduce the comparison

From the root run `blood run rakt.bench` on a committed revision. In an [exported consumer](visibility.md), run the following with Blood 0.0.19.

```sh
blood build finishcheck.main --release -o finish-check
./finish-check verify
./finish-check plain-verify
./finish-check plain
./finish-check
```

The `verify` command checks the complete picture and allocations without recording timings. Running the tool without arguments includes timings. Both save `finish-results/swatches.png`. Left of center are the 20 direct integrations. The same order on the right shows the independently traced paths. The shorter `plain-verify` and `plain` commands check the plain draws alone with clocks off and on respectively. Run all timings separately on an idle host.

![Twenty samples in two groups, from clay and chalk to paint with salt spray](evidence/finish-swatches.png)

The orthographic rays start at a curved 50 mm swatch. The direct sum uses 2,048 equal-area directions on a sphere. The path tracer uses 256 shifted low-discrepancy samples per active reflection branch and follows transmission through a local pane to a striped panel at −75 mm. It samples visible facets with the spherical cap method of Dupuy and Benyoub. It computes its own energy division, refraction, mask blending and visibility. The methods share the recipes, vector operations, input checks and studio lighting. Each run repeats both calculations and compares the unrounded channels, all readings and both displayed images.

The table reports mean absolute RGB errors from the untimed Linux x86-64 release build. Every row has 812 covered pixels. The control turns the studio power to zero, including the rear panel. Emission stays on. The white test measures the largest channel from either method with the studio and the panel replaced by unit white and emission removed.

| Sample | Direct vs paths | Studio off | Peak white |
| --- | ---: | ---: | ---: |
| Terracotta | 0.000297 | 0.2022 | 0.6108 |
| Chalk | 0.000764 | 0.5166 | 0.8758 |
| Brushed copper | 0.001557 | 0.2911 | 0.7542 |
| Brushed brass | 0.001604 | 0.2767 | 0.7004 |
| Blue lacquer | 0.000956 | 0.2075 | 0.5667 |
| Violet silk | 0.000320 | 0.1875 | 0.4519 |
| Ruby velvet | 0.000210 | 0.1373 | 0.4826 |
| Amber film | 0.000326 | 0.3553 | 0.9877 |
| Ocean glass | 0.000334 | 0.3604 | 0.8416 |
| Crystal | 0.000378 | 0.5778 | 0.9354 |
| Cobalt flake | 0.000492 | 0.2137 | 0.8943 |
| Champagne flake | 0.000604 | 0.3029 | 0.9248 |
| Wet slate | 0.000384 | 0.1582 | 0.3356 |
| Dust on bronze | 0.000582 | 0.2185 | 0.8115 |
| Snow on ice | 0.000364 | 0.3464 | 0.7661 |
| Moss | 0.000202 | 0.1541 | 0.3731 |
| Luminous enamel | 0.000938 | 0.2075 | 0.5668 |
| Mother of pearl | 0.000542 | 0.3522 | 0.6067 |
| Aged paint | 0.000275 | 0.1852 | 0.5049 |
| Salt spray | 0.000300 | 0.2189 | 0.7607 |

Across all 16,240 covered pixels, each untimed run traced 13,722,800 paths. Two Linux release processes produced the same `state` digest, `f063de303dbe67758c0837b8f39ef7524b81762aea9f46c39aec15b830ec6b68`. Reproduce within one build. The comparison across machines uses the error limits because math libraries may round differently.

The probe also compares 512 eye directions with the same incident light. After eight warm-ups, record 64 batches per feature. Read `costs` for median and 95th-percentile wall time in ns per batch. It includes preparation and the light and background calculation. It excludes map reads and tracing the background. Each feature must change the accumulated light relative to the base, comparing the slab with the sheet. Every case, including the old plain path and two overlays, returned zero heap allocations and zero managed buffer copies.

## CPU cost and budget check

MacBook Air measurements are pending. These isolated single-threaded runs used a Linux x86-64 AMD EPYC 9V45 virtual machine with 16 GiB RAM and a four-core quota. Run `./finish-check` without arguments in the release build above.

The earlier isolated release [8dbc05f](https://github.com/notakshayp/rakt/commit/8dbc05f2262fbe74fc8f7ee3cffdcee003b5e4a7) and the current [7fe7e48](https://github.com/notakshayp/rakt/commit/7fe7e48dd675d771556e9203b9cbf86e94392389) repeated the same 20 error measurements, ten feature totals and scene-linear digest. All ten cases recorded zero allocations and managed buffer copies.

| 512 samples | Earlier p50 ns | Earlier p95 ns | Current p50 ns | Current p95 ns |
| --- | ---: | ---: | ---: | ---: |
| Existing plain shade | 27,152 | 69,646 | 30,717 | 66,050 |
| Base finish | 42,043 | 79,210 | 42,425 | 53,791 |
| Clear coat | 43,376 | 56,326 | 44,087 | 58,869 |
| Sheen | 42,374 | 44,237 | 43,095 | 75,624 |
| Brushed highlight | 50,006 | 62,324 | 50,267 | 72,249 |
| Thin sheet | 42,184 | 53,010 | 42,875 | 61,684 |
| Solid slab | 55,424 | 69,385 | 56,126 | 86,431 |
| Flakes | 43,516 | 63,967 | 44,358 | 65,799 |
| Glow | 41,963 | 66,241 | 42,674 | 84,277 |
| Two overlays | 149,347 | 238,282 | 150,858 | 232,082 |

- The physical base took 38% longer than the existing plain shade at the current median. Two overlays took 4.91 times as long. The earlier ratios were 55% more and 5.5 times as long. These are whole-case observations. Compare the two routes for plain draws on identical inputs below.
- All 20 samples stayed below the 0.02 error budget. The worst mean error was 0.00160429. Every studio-off control exceeded 0.137. The largest white response was 0.987716. The timed run repeated the untimed digest.
- The tests accepted the exact Economy, Air and Studio limits and rejected an extra layer or read at each level. The most expensive example uses the Air allowance of two overlays. Sampling actual texture files is outside these timings.

### Compare the selected and direct plain routes

The [separate consumer](../examples/consumer/finishcheck/plain.blood) varies normals, metalness, roughness, occlusion, coverage and emission over 512 draws. It shades the original samples and the selected samples with the same rotating light sequence. One loop calls `surface.shade` for both batches. It runs the direct batch first on even iterations and the selected batch first on odd iterations. Each pair also measures selecting all 512 draws before shading either batch.

The `plain` object in the full report contains all 64 steady pairs after eight warm-ups. The shared benchmark checks their order and recomputes the 32nd and 61st sorted durations as p50 and p95. It flags a selected median above 105% of the direct median. Both timing columns exclude selection. If a game rebuilds every draw each frame, it also pays the full selection cost. The heap and copy counters cover both phases including warm-ups. Fixture construction, bit comparisons and digest storage happen outside the timed spans.

All 98,304 measured RGB components must match at the bit level. The consumer also flips one bit in the last blue value. A separate control applies the physical base to an uncoated opaque draw under direct light from each of 512 views. It must differ visibly from the plain model on at least one view, with a sum of absolute RGB differences above 0.001. This control is independent of the 20 studio-off comparisons and of the paired watch images.

With clocks off, the Linux release build matched every channel. Both BLAKE3 digests were `30c7fc5be4c699814d59fbc52f1a7c6ab8a59ef31c6dbd0f6603f93882d5c1a0`. The bit flip was detected and the physical control changed all 512 views. Selection and shading recorded zero heap allocations, heap bytes and managed buffer copies. The 20 swatch errors, 13,722,800 paths, ten feature totals and watch stills repeated the earlier results exactly.

The shared check also reads and decodes the exported comparison image with a 1 MiB file limit. Every tile in both groups of 20 must contain the 812 covered pixels in the expected positions on the opaque studio background.

Five isolated `./finish-check plain` runs and the plain section of a sixth full run used a single pinned CPU. Each entry gives p50, p95 and maximum wall time in nanoseconds per 512 draws. Selection happens once when preparing the draws. Reuse the selected samples to avoid repeating this work.

| Run | Selection | Direct shader | Selected shader |
| --- | ---: | ---: | ---: |
| 1 | 5,448 / 5,688 / 6,840 | 27,091 / 52,610 / 125,991 | 27,091 / 29,235 / 118,770 |
| 2 | 5,328 / 5,378 / 8,343 | 27,111 / 48,503 / 83,918 | 27,091 / 29,505 / 48,183 |
| 3 | 5,398 / 5,919 / 100,563 | 27,271 / 52,550 / 106,702 | 27,262 / 51,818 / 79,380 |
| 4 | 5,348 / 6,540 / 27,121 | 27,101 / 29,244 / 42,064 | 27,101 / 28,904 / 53,511 |
| 5 | 5,438 / 5,519 / 8,263 | 27,682 / 54,763 / 83,226 | 27,652 / 29,876 / 49,625 |
| Full | 5,338 / 8,263 / 58,519 | 27,191 / 28,793 / 42,785 | 27,182 / 27,272 / 116,927 |

All 384 measured pairs alternated order as expected. In each process, the selected median was within 30 ns of the direct median, a difference of at most 0.11%. All six cleared the 5% slowdown check. The slowest individual batches took 100,563 ns to select, 125,991 ns to shade directly and 118,770 ns to shade after selection. The variation in individual durations does not establish a speedup.

Each process matched 98,304 channels exactly, detected the one-bit error and distinguished the physical control on all 512 views. Selection and shading both had zero heap allocations, heap bytes and managed buffer copies.

## Watch the second hand

[Watch the 12-second CPU film](evidence/chronometer.mp4) · [Dial and hands](../examples/consumer/finishcheck/watch_dial.blood) · [Camera and lighting](../examples/consumer/finishcheck/watch_light.blood)

| Existing surface shading | Layered finish |
| --- | --- |
| ![Brass chronometer with a plain blue dial and transparent cover](evidence/chronometer-plain.png) | ![Light reflected by the crystal, with a radial highlight on the brushed dial](evidence/chronometer-finish.png) |

Both images use the same 90 mm lens, 36 mm sensor width, geometry, lamp settings, camera and clock at frame 144, six seconds into the shot. The left uses `rakt.surface.shade` with alpha coverage for the cover. The right switches on the finish route. Look for the reflection crossing the 1.12 mm crystal, stretched light on the dial and bezel, the hands seen through the glass and the sheen along the stitched leather.

The stand-alone [watch](../examples/consumer/finishcheck/watch_case.blood) is original Blood geometry and procedural color. The camera moves around a 44.6 mm case. The hands advance continuously and a balance oscillates three times a second below the dial. The chart and coastline are fictional. No photographs, external models, fonts or downloaded textures are used.

After building the example, run the following in the exported consumer.

```sh
./finish-check still
./finish-check film
ffmpeg -threads 1 -framerate 24 -start_number 0 -i finish-results/watch-%d.png -frames:v 288 \
  -map_metadata -1 -c:v libx264 -preset medium -threads 1 -crf 23 -pix_fmt yuv420p \
  -movflags +faststart -an chronometer.mp4
```

The first command writes `finish-results/plain.png` and `finish-results/finish.png` at four samples per pixel. The Linux x86-64 CPU run printed the following.

```text
frame 144  changed 426695 of 921600 pixels
```

The film writes 288 frames at two samples per pixel. To resume a range, use `./finish-check film 144 288` for frames 144 through 287. An independent run of frame 120 matched the original uncompressed pixel values exactly. FFmpeg is optional for encoding the silent 12-second clip. Each frame is rendered offline at 1280 × 720. The studio approximates a window by a patch around the mirror direction and applies a depth blur near the edges. Use the swatches above for numerical comparisons.

## Import a glTF finish

Use `rakt.gltf.import_finishes(raw,resources,limits)` to read either JSON or GLB. It follows the [ordinary importer's](models.md) one-based IDs, resource policy, diagnostics and limits, with at most 4,096 materials. The original `import` still warns about optional extensions it cannot represent and rejects them when required. The opt-in result holds the original scene and checked `factors(doc,id)`. The [standalone example](../examples/consumer/finishcheck/import.blood) uses a single PNG, two mip chains, two UV sets and eight reads.

```blood
priv fn mapped(doc:rakt.gltf.Finished,id:u64,uv:[rakt.gltf.Uv],
               scale:f64,hand:f64) -> Option<rakt.finish.Material> {
    let map = rakt.surface.cook_finish(doc,id,.Air) ?? return .None
    let _ = rakt.finish.plan(.Air,[rakt.surface.finish_reads(map)]) ?? return .None
    let sample = rakt.surface.finish_sample(map,uv,0,scale,hand) ?? return .None
    .Some(sample.material)
}
```

Cook once at load time. Count each active reference separately even if it shares a texture. Plan the whole stack including masks before sampling. `finish_bytes` counts resident mip bytes. The sampler accepts lit materials, supported bilinear PNGs, mip levels clamped to the last level and UV sets 0 or 1. Mask cutoff and blend alpha control coverage independently of transmission. Pass metres per mesh unit along the slab normal and the mesh tangent's fourth component (+1 or −1). Rotate both the resulting normal and tangent to world space together.

| Khronos extension | Mapping and limits |
| --- | --- |
| [Clear coat](https://github.com/KhronosGroup/glTF/tree/main/extensions/2.0/Khronos/KHR_materials_clearcoat) | Strength × red and roughness × green, with roughness floored at 0.05. All lobes use the same shading normal. A separate coat normal returns `separate_coat_normal` with its path. |
| [Sheen](https://github.com/KhronosGroup/glTF/tree/main/extensions/2.0/Khronos/KHR_materials_sheen) | Decode the color as sRGB, multiply by its linear factor and split the peak channel from the tint. Return roughness × linear alpha in `sheen_roughness`. The bounded velvet approximation has fixed width. |
| [Anisotropy](https://github.com/KhronosGroup/glTF/tree/main/extensions/2.0/Khronos/KHR_materials_anisotropy) | Rotate the decoded red/green direction in the tangent plane by the asset angle, then apply handedness. Blue scales strength. A collapsed active direction is invalid. |
| [Transmission](https://github.com/KhronosGroup/glTF/tree/main/extensions/2.0/Khronos/KHR_materials_transmission) and [IOR](https://github.com/KhronosGroup/glTF/tree/main/extensions/2.0/Khronos/KHR_materials_ior) | Transmission × red and an index of 1–3, default 1.5. |
| [Volume](https://github.com/KhronosGroup/glTF/tree/main/extensions/2.0/Khronos/KHR_materials_volume) | Thickness × green × mesh scale in metres. For positive attenuation distance use −ln(color) / distance per channel. Omission means no absorption. Reject zero distance, black channels at finite distance, excessive absorption or scaled thickness above 10 m. |

## Send a finish to a device

After sampling, collect the visible `part` values of each checked stack in pixel order. Group together parts that share an incident light list. For point and spot lights supply power after distance and cone attenuation. For an environment multiply by the sample's solid angle and set `indirect`. Only those contributions receive ambient occlusion. `rakt.panels.sources` fills caller storage with a 1 × 1 to 64 × 64 midpoint grid for rectangles, discs, balls and tubes at one receiver position. Reuse it across the layers at that point. Narrow highlights and lights very close to the receiver need denser sampling. For the existing uncoated analytic fast path use `rakt.finish.panel`.

1. Use `rakt.finish.integrate(hit,sources)` for the CPU result. For a dispatch call `packet(hits,sources)`. Keep batches within 65,536 hits, 4,096 sources and 67,108,864 pairs. The packer validates the lists and float conversions. It allocates at batch creation. Reuse the returned storage and cache compiled pipelines by `key`.
2. Pass `kernel(packet)` to [the shared shader writer](shared-shaders.md). A single body computes the two endpoint energy shares, stretched GGX highlights, glass offsets, attenuation, direct and indirect response. The CPU samples textures, normalizes frames and supplies mask coverage. Sort by active features when practical. A mixed batch pays for their union.
3. Bind `surface_bytes`, `light_bytes` and a writable buffer of `output_bytes`, followed by the eight-byte `constants` block. Use `groups` groups of 64. Read `response(packet,bytes,index)` for each part, rejecting any size error, bad completion tag or non-finite output. Sum reflection, emission, the weighted background at the exit offset and the uncovered straight-through fraction. Never multiply by mask coverage again.

The physical base uses 64 input and 16 output bytes per part. Coat, sheen, anisotropy, transmission, a volume and glow each add 16 input bytes. Flakes add 32. Transmission, volume and glow each add 16 output bytes. Each light costs 32 bytes. `proof_packet` additionally accumulates unit white throughout the light loop, adding 16 bytes to the result. The ordinary variant omits the accumulator and returns `None` for `white`. The original plain draw continues to bypass the entire calculation.

### Compare with the CPU and traced paths

In the exported consumer, choose the runner for the host. `finishcheck.main --release -- sources` writes all three shader languages to `finish-results` without requiring a device.

```sh
blood run finishcheck.main --release -- sources
blood run finishvk.main --release
blood run finishmetal.main --release
blood run finishdx.main --release
```

The [shared suite](benchmarks.md) selects validated Vulkan on Linux, Metal with `--metal` and Direct3D 12 with `--windows`. It checks all 812 pixels per swatch and the exact hit counts, buffer sizes and variants. Require maximum component error ≤0.001 for RGB, white and transit values, ≤0.00001 m for exit offsets, and white response ≤1.0001. The 0.02 traced-image threshold and dark control above still apply to each swatch. The decoded device picture can differ by at most one display code. Its reference half must match exactly. Eight additional hits exercise grazing glass, ambient occlusion, the four panel shapes, emission, coverage and two mirrored glTF samples. Run these with and without the white accumulator.

On Linux x86-64 with Blood 0.0.19, llvmpipe (LLVM 19.1.7) produced the [same 52,675-byte PNG](evidence/finish-swatches.png) as the CPU. The device is on the left and traced paths on the right. Vulkan validation was silent. The 22 batches repeated every output word across four submissions each.

| Metric | Software Vulkan |
| --- | ---: |
| Largest component difference from CPU | 0.000002406 |
| Largest difference under white light | 0.000001989 |
| Largest exit error including grazing controls | 3.293 µm |
| Peak white response | 0.987584 |
| Worst mean absolute error against paths | 0.001605 |
| Smallest error with the studio off | 0.137283 |

Each row records `device_ns`. Vulkan takes the median of three warm dispatches after one warm-up, Metal times the command including readback blit, and D3D12 times the command list including copies. These checks are offline. Their different timing intervals and a software implementation cannot establish a physical device budget.

## Limits

- The reference follows one scattering event to a luminous studio or through a parallel pane. It does not simulate multiple bounces in a room, curved solid glass exits, interference, polarization or caustics. Sheen and glitter are bounded artistic approximations. The numerical target applies only to the fixed swatches.
- Existing rendering entry points and texture loaders are unchanged. Texture limits count declared reads and cannot audit a game's own sampler. Alter the visual recipe separately from `rakt.surface.Local`.
- The fixed comparisons cover software Vulkan. Metal, physical Vulkan, Direct3D 12 and MacBook Air timings still require their respective devices. The tolerances apply to these scenes. Use the double-precision CPU path for extreme grazing offsets that exceed single-precision accuracy.
