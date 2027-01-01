# Clustered scene lighting

Follow the cart through [Lantern Market](evidence/lantern-market.mp4). The 76-frame clip is a silent CPU replay with 256 lamps at 640 × 360, sampled every two ticks and played at 18 fps. The three CPU images below use the same camera at tick 60 with the same sun, sky, exposure, ambient light, directional fill, geometry and materials.

| 1 point light | 32 lights | 256 lights |
| --- | --- | --- |
| ![Late sun and a single lamp](evidence/lantern-1-60.png) | ![Lights along the lane](evidence/lantern-32-60.png) | ![The lane and lit stalls](evidence/lantern-256-60.png) |

## Use the public interface

1. Keep one [scene lighting state](../engine/scene_lights.blood) from `rakt.lamps.scene_lights()` per world. Start a fresh state when replacing all the geometry. Freeze an atmosphere once for the frame with `rakt.atmosphere.freeze`.
2. Call `rakt.lamps.prepare_scene` with the camera projection, snapshot, local and directional lights, world-space opaque caster triangles, bounds of each changed caster's entire movement and `SceneSettings`. Include offscreen casters. Supply the old bounds when removing a caster and the new bounds when adding one. Opaque triangles are the shadow input. Cutouts need caster geometry matching their silhouettes. A rejected call preserves the previous frame.
3. Give each point or spot lamp a stable unique ID and a finite reach. The engine accepts 256 local lamps and eight extra directional lights. The sun has its own cascades. Each receiver visits its 16 × 9 × 24 grid cell and all directional lights. A cell that may have lost references at the 64-entry limit uses the full list. Receivers outside the grid also use that list, including in reflections.
4. On the CPU, pass a world position, outward unit normal, linear RGB and `false` to `rakt.lamps.scene_sample`. Set the last argument to `true` to test all lamps on the same shadow maps. Both paths evaluate diffuse light, add ambient light and apply the atmosphere's exposure once.
5. For Metal, use `rakt.mac.open_lit_scene` in place of `open_scene` in the [scene setup](metal-consumer.md#use-the-public-api). After preparation, call `rakt.mac.use_scene_lights(mut g,lights)`, then capture or present with exactly the same camera. Leave `SceneViews.sky` and `point` empty. A mismatched lens returns `light_view` and a second light or sky override returns `light_override`. Call `clear_scene_lights` to release the records and resume ordinary scene shading. Both variants retain the scene's material and opacity bindings.

### Keep positions in the same frame

`prepare_scene` and `scene_sample` take world-space doubles. For a compute dispatch, pass every world receiver through `rakt.lamps.scene_receiver(lights,point)` **before** converting it to float32. The result is relative to the camera that built this light table. The lamp positions and cascade rows use that same origin. A new camera needs new receiver offsets.

For a large Metal scene choose one fixed mesh origin near the geometry. Subtract it in double precision before packing each indexed vertex. Use `rakt.mac.use_scene_lights_from(mut g,lights,origin)` and the camera from `rakt.lamps.scene_lens_from(lights,origin)`. Shift the light projection and water height into that frame too. All meshes in the draw must agree on the origin. Moving the camera leaves stationary meshes in place. A change of mesh origin needs a fresh upload.

The ordinary `use_scene_lights` call keeps the world origin. The lit vertex stage uses the unused point-light rows for the low bits of the eye and the main camera height, even in a reflection. It interpolates the displacement instead of subtracting two rounded world positions at the surface. Details already lost in a float32 vertex cannot be recovered. Use the local mesh path before packing such vertices.

[Prism](../examples/consumer/prism/lanterns.blood) supplies the market, lamps and cart motion. [The Metal client](../examples/consumer/prism/lanterns_metal.blood) uses the same triangles, RGB8 inks and lens. The renderer compiles the [shared light calculation](../engine/scene_irradiance.blood) into the fragment stage at setup. It uses the existing `newBufferWithBytes:length:options:` and `replaceRegion:mipmapLevel:withBytes:bytesPerRow:` bindings. Fragment buffer 1 carries the table and texture 3 holds local depth. There are no additional native symbols.

## Shadow and memory budgets

Prism chooses four 256 × 256 texel-snapped sun maps with a 52 m range. Sun maps are rebuilt on the CPU per preparation. Their 1,048,576 bytes are included in the packed table along with light lists and transforms. Metal skips the old shadow draw. The existing light target remains allocated and counted in `target_bytes`.

The first eight lamps request local shadows. A spot uses one tile and a point can use six. The shared 2048 × 2048 atlas caches depth across frames. Prism permits at most eight tile redraws per preparation, including the first. A new tile awaiting depth contributes no light. An already valid tile may keep its previous caster depth while waiting. Inspect `work.waiting`, `work.refused`, `work.drawn` and `work.kept` separately.

The CPU reports atlas payload plus tile records, retained upload patches, changed patch bytes and packet size separately. Metal copies a new table and updates changed ready tiles by content. With pending submissions, a changed texture gets a new allocation and a copy of all ready tiles. The redraw budget limits raster work. A fresh allocation can require more copies. `SceneReport.lighting` reports the most recent binding. Drawing again reuses that binding. These figures exclude allocator overhead, driver memory and in-flight copies.

## Reproduce

Use Blood 0.0.19. Run `blood run rakt.bench` on the committed checkout for the [shared report](benchmarks.md). For an isolated run, export the consumer and its public kit from the repository root.

```sh
set -e
stage=$(mktemp -d)
git archive HEAD examples/consumer | tar -xf - -C "$stage"
root="$stage/examples/consumer"
git archive HEAD LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal | tar -xf - -C "$root/kit"
cd "$root"
blood run prism.lanterns --release
blood run prism.lanterns --release -- --film
```

The first run checks nine poses per lamp count at 320 × 180. It saves images under `prism-results/lanterns`. The film command writes a separate sequence under `film` and skips the expensive exhaustive comparison. The benchmark validates all three tick-60 image hashes against the files.

On Linux with Vulkan 1.3, its development headers, Khronos validation layers and glslangValidator, run `blood run shadecheck.main --release -- lanterns` from the same export. It uploads the same light table, atlas and CPU-visible receivers. It compares the final dispatch against the exhaustive CPU result, allowing one RGB code of rounding. Timestamps bracket dispatch work and its barriers. They exclude input preparation, shader compilation, uploads and presentation. The first sample is separate. The median and p95 of five more samples are the third and fifth ordered values.

On an Apple Silicon desktop run `blood run rakt.bench -- --metal` at the root. For only this scene use the exported consumer.

```sh
cd "$root"
mkdir -p Scene.app/Contents/MacOS Scene.app/Contents/Resources
cp prism/Info.plist Scene.app/Contents/
cp kit/platform/scene.metal Scene.app/Contents/Resources/
echo lanterns > Scene.app/Contents/Resources/scene-check.txt
blood build prism.main -o Scene.app/Contents/MacOS/prism
codesign --force --sign - Scene.app
codesign --verify --strict Scene.app
open -n -W Scene.app
cat prism-results/scene-lanterns.json
```

Expect 27 offscreen comparisons and 27 live presentations with GPU timestamps. The client saves CPU and Metal images at tick 60, rejects a stale camera and requires zero tile writes on an identical rebind. A pixel fails if any channel differs by more than two codes. The limits are 1% of all pixels and 0.1% of pixels with four neighbors on the same visible triangle. Missing devices have separate skipped rows. A requested Metal run must succeed.

## Observed on Linux x86-64

Blood 0.0.19 release build on a shared AMD EPYC 7763 host, four-worker setting. The CPU comparison found zero changed RGB values across 1,343,241 surface samples. Times include other local work and describe this run only. Preparation includes CPU shadow generation and table packing. Shading excludes visibility, the exhaustive comparison and PNG encoding.

| Lamps | Clustered tests | All tests | Max tiles drawn | Packet peak (B) | Prepare p95 (ms) | Shade p95 (ms) |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 316,334 | 447,747 | 6 | 1,074,112 | 26.48 | 20.51 |
| 32 | 1,549,547 | 14,327,904 | 8 | 1,116,312 | 30.58 | 39.68 |
| 256 | 8,466,155 | 114,623,232 | 8 | 1,266,364 | 86.01 | 89.12 |

The atlas and tile records used 16,783,136 bytes. Cached patches peaked at 9,699,328 bytes. The 256-lamp walk changed 16,384,000 bytes of local depth over nine poses. It ended with zero waiting tiles. All 256 reach probes passed. The largest change in visibility across 256 cascade boundary pairs was below 0.0000431. Twelve camera poses spaced 1 mm apart gave 11,264 comparisons. Mean absolute change was 0.000000309 with snapping and 0.000748 without it. Noon and midnight produced different ground and sky colors.

The [range control](../examples/consumer/prism/lanterns_range.blood) repeats a 320 × 180 view at X = 0 m and X = 524,288 m. The camera is 1/64 m to the right of the first receiver. A white lamp 1/32 m to its right has a reach of 3/128 m. At each origin 20,000 samples should be dark and 20,000 samples 1/64 m nearer the lamp should be bright. The old path lit all 20,000 distant misses, with a worst error of 145 codes. On llvmpipe both `origins` entries now show 40,000 samples, `outside` = 7039851 (RGB 107, 107, 107), `inside` = 16579836 (RGB 252, 252, 252) and zero difference from the CPU. The suite requires the two populations to stay distinct and their colors to agree across the translation.

Mesa llvmpipe with LLVM 19.1.7 processed 197,165 visible receivers across four comparisons with no validation messages. Eight pixels differed by one code and none by more. Peak bound storage was 21,193,404 bytes. For 256 lamps at tick 60 the median and p95 were 19.872 and 24.814 ms. At tick 120 they were 21.073 and 48.775 ms. The software Vulkan check covers the shared calculation. It cannot establish physical GPU timing or Metal raster agreement. Both hardware runs remain outstanding.
