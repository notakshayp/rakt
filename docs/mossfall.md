# Mossfall

A moving geometry and interaction test in an external Blood game. A courier waits by a lamp on the lakeshore. At 30 ticks per second, the automatic path takes 36 seconds. The camera walks through a shelter, looks through an opening and approaches the courier. The interaction changes the lamp and face colours. The last turn looks across the water.

[Watch the fixed-step walk with sound](evidence/mossfall-route.mp4) or [reproduce the 720p checkpoints](#continuous-replay-and-paired-controls). The [waterfall comparison](mossfall-waterfall.md) shows the connected panels at the final route pose.

## Inspect the geometry

These are the actual 320 × 180 CPU diagnostic images from a Linux x86-64 run at e84d673. They match a separate run at 20474d0 byte for byte. The camera projection for the scene is 1280 × 720. The images use face normals, a shadow probe and flat swatches for mapped materials. Use them to find lost triangles or selection errors. They do not measure Metal appearance or frame time.

| 0 · Approach | 420 · Shelter | 564 · Look right |
| --- | --- | --- |
| ![Path to the shelter](evidence/mossfall-0.png) | ![Under the roof](evidence/mossfall-420.png) | ![Opening toward the lake](evidence/mossfall-564.png) |

| 775 · In reach | 825 · Interaction | 1079 · Falls |
| --- | --- | --- |
| ![Courier before interaction](evidence/mossfall-775.png) | ![Courier at the trigger](evidence/mossfall-825.png) | ![Cliffs and falling water](evidence/mossfall-1079.png) |

The lamp uses the shared finite light. At tick 825 the gallery draws the same pose with the lamp off. Owners and depth must match, at least 128 courier pixels must change, and the ground, cliffs and falls must stay identical.

| 825 · Lamp off | 825 · Lamp on |
| --- | --- |
| ![Courier with the lamp off](evidence/mossfall-825-unlit.png) | ![Courier lit by the lamp](evidence/mossfall-825.png) |

Two 1,080-tick simulations produced the same gameplay digest, triangle totals and geometry traffic. The shelter ray hit on 267 ticks, the courier was in reach on 218 and the near mesh was selected on 429. Reach requires a ray hit and the courier in the player's forward cone. Only tick 825 triggered the automatic cue. Across the three views, 2,119 instances omitted from the main camera still contributed to the shadow or reflection list. The 12 slots peaked at 376,760 bytes of packed geometry. The initial upload was 362,760 bytes and the total including all replacements was 81,890,496 bytes. These counts exclude textures, driver allocations and other renderer resources.

Run `blood run rakt.bench` from the repository root at a committed revision with Blood 0.0.19. The suite writes `mossfall-<tick>.json` and eight PNGs per pose beside the benchmark report. For a portable replay in isolation, run the following from the root.

```sh
set -eu
stage=$(mktemp -d)
git archive HEAD examples/consumer | tar -xf - -C "$stage"
root="$stage/examples/consumer"
git archive HEAD LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal | tar -xf - -C "$root/kit"
cp docs/evidence/ember.wav "$root/"
cd "$root"
blood check
blood test
blood run prism.mossfall
```

The export writes `prism-results/mossfall/pose-<tick>.json` with the camera, inputs, simulation flags, inventory and 36 decisions. In [audit_scene](../engine/scene_audit.blood) the view bits are 1 for the light, 2 for the reflection and 4 for the main camera. Each view lists one decision per asset in inventory order. The game declares its channel requirements before selection. The engine checks the live handle and accounts for missing inputs separately from visibility.

[The gallery](../examples/consumer/prism/hollow_gallery.blood) compares every pixel of all seven outputs against the same pose submitted without culling. The eighth file, `all`, retains the reference colour. Read labels as 24-bit RGB integers. Zero in `owners` marks the background.

| Suffix | Meaning |
| --- | --- |
| `color` | Shadowed geometry with diagnostic material colours |
| `depth` | Linear eye depth from white at zero to black at 68 m |
| `normals` | Camera-facing world face normal mapped from −1…1 to RGB |
| `material` | High byte of the packed material word for legacy faces, or `0x980000 + slot` for a typed material |
| `shadow` | White for lit surfaces, dark grey for a blocker in the light probe |
| `owners` | One-based game asset ID |
| `detail` | Selected tier plus one |

For [#3](https://github.com/notakshayp/rakt/issues/3), the **Mossfall route** benchmark archives 49 complete 320×180 PNGs across ticks 0, 420, 564, 775, 825 and 1079, including the tick-825 `unlit` view. Each input must be a regular file no larger than 256 KiB. The planned `color` and unculled `all` must have identical decoded pixels at each tick, and all six decoded color views must be distinct. The benchmark retains the original PNG bytes and the six pose records.

From the repository root, run `blood test -k "Mossfall route rejects incomplete captures"` with the pinned compiler. The test accepts intact captures, then rejects a repeated color pair, a changed `color` without its matching `all`, an `unlit` image missing its last byte, and a valid PNG of the wrong size. A matching replacement pair from a distinct pose or a same-sized substituted diagnostic can still pass this archive check. The foreground Metal run below measures device rendering and display timing separately.

## Check the wet trail materials

For [#3](https://github.com/notakshayp/rakt/issues/3), Mossfall now binds the stream, the gravel beneath the shelter and the hanging foliage from one scene color atlas. The water retains its Y = 0 reflector and the original color pattern. The gravel uses a separate linear roughness map, and the foliage samples its own alpha-cutout island. The original geometry and collision volumes stay in place.

In separate SDK exports of [00b58a4](https://github.com/notakshayp/rakt/commit/00b58a4a53e1d70615e7a35ff1c578c2e64ad1eb) and this revision, run `blood run prism.mossfall --release` and collect `prism-results/mossfall/pose-420-material.png`. The following 320 × 180 CPU material ID maps use the same camera at tick 420. RGB encodes material IDs. These maps show assignment and geometric coverage. Atlas shading, alpha-test coverage on the route, reflections and frame pacing still need Metal captures.

| Legacy UVs and flat gravel | Local UVs with typed gravel and stream |
| --- | --- |
| ![Legacy material slots alongside the trail](evidence/mossfall-material-420-legacy.png) | ![Typed material slots at the same camera pose](evidence/mossfall-material-420-typed.png) |

| Asset and tick | Legacy ID | Current ID | Matching geometry pixels |
| --- | ---: | ---: | ---: |
| Gravel, 420 | `0x000001` | `0x980001` | 6,440 |
| Stream, 420 | `0x0000a0` | `0x980000` | 5,118 |
| Foliage, 0 | `0x0000c0` | `0x0000d0` | 174 |

Run `blood run prism.mossfall_materials --release` in the current SDK export with Blood 0.0.19. It samples the cooked atlas data at texel centers and checks the three affected meshes against their legacy position and index bytes. The foliage count is from a 16 × 16 grid of local sample positions at level zero and the corresponding texel centers in the two smaller mips. Roughness uses byte units.

```json
{"ok":true,"water_roughness_legacy":27,"water_roughness_typed":27,"gravel_roughness_legacy":null,"gravel_roughness_typed":[52,166],"foliage_legacy_opaque":128,"foliage_island_opaque":[82,21,5],"equal_positions_and_indices":true}
```

The 1,080-tick Linux x86-64 native runs matched every depth, owner, normal, shadow and detail map across the six poses. The six JSON poses differ only in the terrain's required and accepted UV channel. Both runs produced the same gameplay digest, cue at tick 825, per-pass triangle totals and packed geometry byte totals. Run `blood run prism.mossfall_reach --release` in either export to reproduce the same blocked and clear interaction. The **Mossfall materials** benchmark checks the atlas sample results and the bound selector masks. With `--metal`, **Mossfall on Metal** also checks the published material revision before measuring the route.

The three static meshes add 10,176 indexed selector word reads at initial upload. In the same native replay, total vertex tag reads fall from 3,390,260 to 3,386,495 and upload index reads stay at 1,540,692. Both replays submit 60,406,928 packed bytes, including 2,158 vertex-only updates. These are CPU admission counts.

## Check interaction reach

In the exported SDK, run `blood run prism.mossfall_reach --release` with Blood 0.0.19. The **Mossfall interaction** benchmark uses this same command. The probe presses interact from the tick-825 camera pose with a solid blocker, a clear path, a 4 mm strip on the sightline and the same strip 7.5 mm below the sightline. The ray points toward the courier and stops at the courier or the 1.32 m forward limit. The cue is a gameplay event.

For the before run, export [4f4126b](https://github.com/notakshayp/rakt/commit/4f4126bec5d33bac6f8dc36fc8bfcef0cfa259c7) and copy only the current `mossfall_reach` function into `prism/hollow_route.blood`. The [native Linux comparison](https://github.com/notakshayp/rakt/actions/runs/52785924581/job/163386498229) observed these reach, lamp and cue results.

| Tick-825 press | Previous | Corrected |
| --- | --- | --- |
| Solid blocker | All false | All false |
| Clear path | All true | All true |
| Strip on the sightline | All true | All false |
| Strip below the sightline | All false | All true |

The probe exited 1 before the change and 0 after it. Both complete 1,080-tick CPU routes produced the same gameplay and mesh digests, 218 reachable ticks, the cue at tick 825, and identical bytes for all 49 PNGs and six pose records. This exercises the shared gameplay and collision logic. Foreground Metal and frame pacing are measured separately.

## Continuous replay and paired controls

[Watch the 36-second walk with sound](evidence/mossfall-route.mp4). This is a fixed-step CPU recording from the public game. The camera and light render at 1280 × 720 and 768 × 432 respectively. The reflection uses the camera extent. There are 1,080 consecutive frames at 30 Hz. The route starts above the tree line, passes wet gravel and a pane of glass, stops at the courier, switches on the lamp and turns to the falls.

The original, low-polygon geometry is intentional here. Use these pairs to isolate shading changes. Both sides have identical geometry, inputs, camera, seed 7 and tick. The left side disables the sky and outdoor effects in the new CPU reference. The right side uses the game's frozen sky and weather. Neither side is a device capture.

| Tick | Clear control | Outdoor lighting |
| --- | --- | --- |
| 0 · Ridge | ![Clear ridge](evidence/mossfall-clear-0.png) | ![Ridge in light rain](evidence/mossfall-lit-0.png) |
| 564 · Window | ![Open frame](evidence/mossfall-clear-564.png) | ![Sky reflected from the pane](evidence/mossfall-lit-564.png) |
| 825 · Lamp | ![Clear lighting at the courier](evidence/mossfall-clear-825.png) | ![Contact shadow at the courier](evidence/mossfall-lit-825.png) |
| 1079 · Falls | ![Still water](evidence/mossfall-clear-1079.png) | ![Reflection on moving water](evidence/mossfall-lit-1079.png) |

[Disable just the finite point source at tick 825](evidence/mossfall-dark-825.png) to isolate its effect. The lamp mesh retains its lit tint. An independent range test puts the whole receiving triangle beyond a 0.5 m light and then within reach of a 1 m light. The existing geometry diagnostic checks that switching the lamp leaves the ridge, ground and waterfall unchanged.

The serial reference, shared reference and Metal scene calls accept times from −100,000,000 to 100,000,000 seconds, inclusive. Use `rakt.spatial.scene_time_valid(seconds)` to check an input. A nonfinite time or one outside this interval returns `invalid_time` before the camera uniforms change. The check happens in double precision because 100,000,001 seconds rounds back to the limit as a float32.

Continue inside the independent export above. The first command renders six checkpoints. The second writes every frame and the sound track. Only encode a successful export.

```sh
blood run prism.mossfall_reference --release
blood run prism.mossfall_reference --release -- film
cd prism-results/mossfall-film
ffmpeg -framerate 30 -start_number 0 -i frame-%d.png -i route.wav -map_metadata -1 \
  -c:v libx264 -preset medium -crf 21 -maxrate 1950k -bufsize 2600k -vf 'scale=in_range=pc:out_range=tv:out_color_matrix=bt709,format=yuv420p' \
  -colorspace bt709 -color_primaries bt709 -color_trc bt709 -c:a aac -b:a 96k -movflags +faststart Mossfall.mp4
ffprobe -v error -count_frames -show_entries stream=codec_name,nb_read_frames,duration,avg_frame_rate,sample_rate,width,height -of compact Mossfall.mp4
```

On Linux x86-64 with Blood 0.0.19 the six camera images matched unculled controls for all 5,529,600 pixels. Every checkpoint crossed the near plane. At tick 564 glass contributed to 530,915 pixels. At tick 825 the light reached 254,202 pixels including 72,606 with screen-space contact. At tick 1079 the stream showed reflected geometry on 230,742 pixels. The input digest is `67fb5a7a9edb8079d9bdb254ba77fe04b973f502e5cbc6778a908fdd2bb4a325`. The recording starts the 70,000-sample public clip at sample 660,000 of 864,000 (tick 825 at 24 kHz). The clip contains 8,401 quiet samples before its first nonzero sample. The portable benchmark compares the complete waveform, including both silent margins, byte for byte.

The [shared CPU renderer](../engine/reference_workers.blood) keeps triangle order within each band of rows. Each pass first completes its depth plane. The colour pass can then look up contacts and shorelines across band boundaries without reading incomplete work. A lookup table uses the same transfer function for every possible channel value. The serial control still converts each sample directly. Use `BLOOD_THREADS=4` before the two commands above to request four workers. Check `workers` for the actual width.

At each checkpoint the shared renderer agreed with the serial renderer on every pixel and counter. Repeating the reference run at widths 1, 2, 4 and 5 preserved all six images, the game state and the track. Before the cutout correction, the [four-worker export](https://github.com/notakshayp/rakt/commit/fcf492cf1fc771069fc126c54960bc56f926d8ce) matched all 1,080 distinct PNGs and the entire WAV from the earlier serial export byte for byte. The table and stage breakdown below record that comparison.

| 720p CPU capture on Linux | p50 | p95 | p99 | Peak process RSS |
| --- | ---: | ---: | ---: | ---: |
| Earlier serial run | 490.222 ms | 1,384.226 ms | 1,955.014 ms | 45,228,032 bytes |
| Four workers | 134.751 ms | 307.946 ms | 464.158 ms | 47,906,816 bytes |

These timings exclude simulation and PNG encoding. Other work on the machine varied between runs. Both runs missed the 33.3 ms frame budget at every reported percentile. M5 presentation still needs a device measurement.

The film receipt includes `frame_ns` and five `stages_ns` fields for each checkpoint. The following measurements are in milliseconds. Each row represents one frame. At the falls, pixel shading took 192 of the 213 ms. The separate `serial_us` control and the unculled image comparison take place outside the frame timer.

| Tick | Setup | Shadow | Reflection | Camera | Shade | Frame |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 0 | 3.89 | 22.93 | 60.79 | 52.58 | 83.50 | 223.69 |
| 420 | 0.85 | 4.49 | 12.33 | 36.53 | 85.25 | 139.44 |
| 564 | 0.53 | 4.28 | 7.64 | 9.51 | 100.88 | 122.98 |
| 775 | 0.58 | 4.37 | 9.90 | 15.60 | 89.53 | 119.97 |
| 825 | 0.58 | 4.75 | 10.88 | 14.84 | 104.60 | 135.66 |
| 1079 | 0.54 | 3.97 | 6.79 | 9.09 | 192.16 | 212.54 |

Two focused controls cover depth and coverage. At 160 × 90 a pane at 2 m tinted 7,396 sky pixels even when the camera stopped at 1 m. The corrected camera now produces the same image as removing the pane. At 2 m and 3 m the pane remains visible. Run `blood test -k 'scene reference respects' --engine native` from the root. The Metal proof also captures `pane-clear.png`, `pane-clipped.png` and `pane-visible.png` outside the timed walk. The benchmark checks the full clipped image against the clear sky, then requires a tinted centre and an unchanged corner in the visible control.

For foliage, a 4 × 4 chart places one opaque red column next to three transparent columns. Changing the hidden RGB from black to blue used to tint the visible edge. Both direct cutouts and materials with a cutoff now get colour and alpha from the same nearest texel and mip. The ordinary opaque and roughness filters remain bilinear. Relative to the earlier reference, the corrected ridge changes 612 lit pixels and 679 clear pixels. The other five checkpoint pairs, the lamp control and all visibility counts agree exactly.

In the linked film the changed cutouts appear in frames 0 through 411. Frames 412 through 1,079 and the whole WAV matched the earlier export byte for byte. The four-worker recapture ran alongside several builds. Its CPU p50 / p95 / p99 were 401.603 / 850.179 / 1,249.604 ms and process RSS peaked at 47,841,280 bytes. For a timing comparison, rerun both revisions with the same worker limit and no competing workloads.

The [CPU reference](../engine/reference_scene.blood) clips to the water half-space and the lens, interpolates vertex colours and UVs on the source plane, tests opacity before writing depth and filters colour and roughness at the projected mip level. It resolves the independent light and reflection lists, the atmospheric exposure, a vertical pane, distance haze, rain, rippled water and a shoreline term. The CPU uses source face normals and a nearest mip level. Metal uses derivatives, quantized targets and trilinear filtering. Their agreement test compares the 36 individual draw decisions per pose, gameplay and the cue. Within each renderer culling must preserve its own image exactly. Screen-space contacts can only account for visible blockers. The glass reflects the sky and a rim highlight. It does not render another camera.

Use `blood run prism.mossfall_inspect --release -- 825 normals` for an agent-readable image plus the exact state, selected tiers and all decisions. The first argument accepts ticks 0 through 1079. Choose `color`, `depth`, `normals`, `material`, `shadow`, `lod` or `owners` for a 320 × 180 diagnostic, or `lit` for a 1280 × 720 resolve. Decode `png_base64` as a PNG. The query replays from tick zero and needs no previous capture or display.

## Reuse across animation frames

The standalone route compares full index generation with the last successfully submitted topology. The meadow, falls and lamp keep fixed indices. Only the courier's switches between the far tier, open eyes and closed eyes require a new pair. A short proof can jump over several blinks. A manual player can reverse at the detail boundary. Neither path guesses the previous topology from the current tick.

| CPU replay measure | [Previous revision](https://github.com/notakshayp/rakt/commit/c722ce3906fa8c0d787c4c7eb42a7c001f9f49c3) | This route |
| --- | ---: | ---: |
| Vertex-only updates | 2,158 | 3,229 |
| Generated index bytes | 6,162,768 | 226,536 |
| Total packed bytes submitted | 60,406,928 | 54,470,696 |
| Indices inspected on upload | 1,540,692 | 56,634 |
| Camera triangles | 10,773,658 | 10,773,658 |
| Warm mesh allocations | 0 | 0 |

The CPU totals exclude Metal allocations. All 49 prior geometry PNGs matched. The five later pose receipts changed only in cumulative uploaded bytes. The first matched exactly. CPU timing varied with load, so these results establish the byte and work counts only. The fixed-step renderer reports its own render cost excluding PNG encoding. Compare the M5 budget only with `walk` presentation receipts.

The renderer packs the light, mirror and camera uniforms in one reusable 256-byte host buffer. A test alternates weather and lamp state over 180 writes, checks the inactive fields and counts zero heap allocations during the loop. Each device copy finishes before the next record overwrites the host bytes.

The renderer writes to shared Metal buffers only after checking `storageMode`, `length` and `contents`. The new native bindings are `contents` and `memcpy`. A queued reader forces a fresh vertex buffer. Two sets of camera, light and reflection uniforms rotate with the target sets. Shutdown drains submissions before freeing either set. For the synchronous 1,080-frame walk, check `updates` for 21 full pairs, 3,229 in-place vertex writes, zero replacement vertex allocations, three uniform allocations and 3,237 in-place uniform writes. These are device test requirements. Use the recorded counters to check the result on a Mac.


## Historical geometry comparisons

The comparisons below use the linked revisions before the wet trail materials. Their matching image and pose results apply to those pairs.

### Check packed geometry uploads

Run `blood run prism.mossfall --release` from a fresh SDK export with Blood 0.0.19. The CPU replay and Metal game use the same upload rule. They submit the lamp at first draw and when its light state changes, and continue to update the meadow, waterfall and courier at each submitted frame. Sparse captures compare the light state against the last submission.

| Native Linux x86-64, 1,080 ticks | [2e2381b](https://github.com/notakshayp/rakt/commit/2e2381b72c94570edd9951fa602c6fca4838a473) | State-based uploads at [e901742](https://github.com/notakshayp/rakt/commit/e901742ac1a807a65096d24c6181ba0c435b22ed) |
| --- | ---: | ---: |
| Lamp uploads | 1,080 | 2 |
| Packed geometry committed by the CPU replay | 81,890,496 B | 80,295,056 B |
| Peak logical resident geometry | 376,760 B | 376,760 B |

The **Mossfall route** benchmark checks the two lamp uploads and packed geometry total. Both exports produced the same gameplay digest, cue at tick 825, and 49 byte-identical CPU images. All six pose records matched after excluding only `audit.geometry.uploaded_bytes`. The reduction is 1,595,440 packed bytes per route. Device transfer and frame pacing still require the Metal run below.

### Measure CPU mesh staging

Use `blood run prism.mossfall --release` in the SDK export above. The CPU replay and Metal uploader clear and refill one staging mesh. The Metal upload copies the packed vertices and indices before the next fill. The CPU gallery still prepares its own meshes.

| Native Linux x86-64, 3,238 preparations after tick zero | [4568b0b](https://github.com/notakshayp/rakt/commit/4568b0b01923dda116238eb53ff0306991c10201) fresh buffers | Reused staging at [47fa90b](https://github.com/notakshayp/rakt/commit/47fa90b7af4a5d479b7177e4d54bd3ab9a706ed5) |
| --- | ---: | ---: |
| Heap allocations while preparing meshes | 49,202 | 0 |
| Cumulative heap bytes allocated during preparation | 254,202,512 B | 0 B |

For the baseline, export the linked revision and copy in the updated `prism/hollow_route.blood`. Inside `hollow_replay`, remove the shared `let staging = hollow_mesh()` and replace the `prepare_hollow` call with the baseline's fresh construction, `let staging = hollow_asset(i,t,s.near,s.active)`. The report still prints, and its new zero-allocation check fails. The counters cover only mesh fills after the initial scene upload. They exclude initial allocation, inspection, driver memory and draw or display timing.

Both runs submitted 80,295,056 packed bytes. The `mesh_digest` over every submitted vertex and index buffer was `3e3b2c82efff5dea4cb49693d78b632b25f2b1c71bad20ebede7ef52b77d752a`. All 49 CPU PNGs and six pose records matched byte for byte, with the gameplay digest unchanged and the cue still at tick 825. The **Mossfall route** row checks the warm allocation counts and verifies the packed digest across both replays.

### Measure draw list reuse

In [#3](https://github.com/notakshayp/rakt/issues/3), the Metal scene renderer keeps storage for the shadow, reflection and camera draw lists on its owner thread. Encoding consumes each list before the next submission can refill it. The owning `scene_plan` API remains available for isolated queries.

Run `blood run prism.mossfall --release` in the exported SDK above with Blood 0.0.19. The two route replays plan from the same geometry at the same ticks. One reuses the lists and the other starts with fresh lists at every tick. Each pass checks the ordered handles and index counts against the CPU audit.

The three chunk passes now prepare their clipping planes in fixed storage. A view needs the near plane, four side planes, an optional far plane and, for a reflection, the water plane. Callers of `projection_frustum` and `reflection_frustum` can still append their own planes to the returned list.

| Planner memory on native Linux x86-64, 1,079 calls after tick zero | [4af08e2](https://github.com/notakshayp/rakt/commit/4af08e2419c2c913ddd938e1953c944c56adfb85) | Fixed plane storage at [8e125b1](https://github.com/notakshayp/rakt/commit/8e125b1a4d711a4427cbac96bb28e26388a77dca) |
| --- | ---: | ---: |
| Reused lists, heap allocations | 6,474 | 0 |
| Reused lists, cumulative allocation bytes | 1,916,304 | 0 |
| Fresh lists, heap allocations | 15,336 | 8,862 |
| Fresh lists, cumulative allocation bytes | 3,857,568 | 1,941,264 |

Export both revisions and run the same command to reproduce the counts, then compare their `prism-results/mossfall` directories with `diff -r`. All 49 CPU PNGs and six pose records matched byte for byte. The geometry digest, gameplay digest and cue at tick 825 also matched. The **Mossfall route** row requires zero warmed heap allocations and zero cumulative allocation bytes for the reused planner. The counters cover CPU draw planning, outside mesh packing, driver storage and display timing.

### Measure material slot validation

The scene uploader checks cutout and typed material selectors in one pass when the mesh uses those selectors. It keeps each result independent so the same upload errors take precedence as before. The public single-selector queries remain available.

Run `blood run prism.mossfall --release` in the standalone export. The same 1,080-tick scene runs once with the combined check and once with two separate queries. The report counts indexed corners for each complete selector scan. The mixed-selector unit test checks both tags, conflicting corners, and indices outside the vertex buffer.

| Native Linux x86-64, 1,080 ticks | Separate cutout and material checks | Combined check at [9f3a467](https://github.com/notakshayp/rakt/commit/9f3a467cfa44e44a55b61f1e2e4d76a20602f7c6) |
| --- | ---: | ---: |
| Material selector corner reads | 13,025,448 | 6,512,724 |
| Packed geometry submitted by the CPU replay | 80,295,056 B | 80,295,056 B |

The two checks produced the same slot masks and geometry digest. Compared with [cd55b17](https://github.com/notakshayp/rakt/commit/cd55b17284bc4cfbb1da3febd788b0d9d265003a), the 49 CPU images, six pose records, gameplay digest and cue at tick 825 all matched. The read count excludes mesh bounds and index validation. It does not measure Metal uploads, rendering, or presentation timing.

### Measure index reads before upload

Scene uploads now validate index bounds during the selector scan. On the same native 1,080-tick route, the separate layout and selector calls read 13,025,448 indices. The combined call reads 6,512,724. Run `blood run prism.mossfall --release` and compare `separate_layout_index_reads` with `upload_index_reads`. This count follows complete Blood index traversals. Packed position bounds are still computed from the vertex buffer, and the foreground Apple test below measures rendering and presentation.

Run `blood test -k 'scene chunk layout' --engine native --release` to reproduce the error-order control. When the first triangle mixes selector classes, an invalid index in a later triangle or a non-finite packed position still rejects the mesh layout. Compare the exported `prism-results/mossfall` directories at [5a92cb2](https://github.com/notakshayp/rakt/commit/5a92cb2ad6523cf1bd3d2029471794a0613e41f5) and [53f3533](https://github.com/notakshayp/rakt/commit/53f35339cdd41d915b068ee6ec1d3c4f806701ab) for the 49 matched CPU images and six poses.

### Validate meshes with no atlas selectors

If a mesh has fewer packed vertices than indexed corners, scene admission checks one high byte per vertex for the two reserved atlas tags during the position bounds pass. An entirely untagged stream still goes through the full index and position checks. Finding either tag stops the byte probes and uses the existing triangle selector check, even if the tag is on an unused vertex. The check skips the probes when the mesh has as many vertices as corners or more.

Export the SDK at [53f3533](https://github.com/notakshayp/rakt/commit/53f35339cdd41d915b068ee6ec1d3c4f806701ab) and [d9e955b](https://github.com/notakshayp/rakt/commit/d9e955b09368886ebd16b8ac998b6e432749140d). In each export, run `blood run prism.mossfall --release` with Blood 0.0.19. Compare `vertex_tag_reads`, `slot_corner_reads` and `upload_index_reads`, and compare the two `prism-results/mossfall` directories with `diff -r`.

| Native route check | Previous | Current |
| --- | ---: | ---: |
| Packed vertex tag byte reads | 0 | 3,390,260 |
| Indexed selector word reads | 6,512,724 | 0 |
| Index reads for upload validation | 6,512,724 | 6,512,724 |

The standalone route verified both selector classes on the cue-time near courier mesh, with the expected atlas masks and full corner validation after the first tagged vertex. The main route kept all 1,080 gameplay ticks, cue 825, all 80,295,056 packed bytes and all 55 CPU files. The **Mossfall route** row checks the logical CPU reads. These counts exclude memory transactions, GPU timings and frame delivery.

### Retain the meadow and waterfall indices

On the first draw the game uploads both buffers for every chunk. On later draws the meadow and waterfall replace their vertices and keep the same immutable index buffers. The courier continues uploading both buffers because its LOD and blinking change topology. Call `rakt.mac.replace_scene_vertices` after an ordinary scene upload when the index data will stay resident. The vertex count must match, every position must be finite, and neither buffer layout can select a typed material or a cutout island. Use `upload_chunk` for topology or selector changes. The renderer publishes the new buffer and bounds together, preserving the handle and draw order.

In standalone exports of [8a8539c](https://github.com/notakshayp/rakt/commit/8a8539cc824f953c60ddccb7ae80f0430ea100ec) and [5425089](https://github.com/notakshayp/rakt/commit/5425089ef567b0d6a1e9b1387c24eba4c6ebd8e4), run `blood run prism.mossfall --release`. The later report includes the full-upload replay in `full_upload_bytes` and verifies the original index bytes throughout both animated meshes.

| Native Linux x86-64, 1,080 ticks | Previous | Vertex-only replacement |
| --- | ---: | ---: |
| Vertex-only updates | 0 | 2,158 |
| Packed index bytes retained instead of submitted again | 0 | 19,888,128 B |
| Total packed geometry submitted | 80,295,056 B | 60,406,928 B |
| Index reads during upload admission | 6,512,724 | 1,540,692 |
| Peak logical resident geometry | 376,760 B | 376,760 B |

Compare the 49 PNGs with `cmp`. For the six `pose-<tick>.json` records, remove only `.audit.geometry.uploaded_bytes` from each revision with `jq -S 'del(.audit.geometry.uploaded_bytes)'` before comparing. All six records then match, along with the submitted geometry digest, gameplay digest, ordered draws and cue at tick 825. The benchmark counts Blood-side submission bytes and validation reads. GPU transfer, driver allocations and frame pacing need foreground Metal measurements. The focused `scene vertex updates` test exercises changed sizes, non-finite positions, tagged vertices, stale handles and failed commit accounting.

### Measure the index data generated by the game

After the first upload, the wind meadow and waterfall now generate only their animated vertices. The full replay still builds fresh indices and compares its packed geometry digest with the vertex-only replay, which uses the first upload's indices. The courier, initial upload and lamp change still build complete meshes.

Export the SDK at [2d52c34](https://github.com/notakshayp/rakt/commit/2d52c343f5e973276d6d9a79eb09d50898566f7d) and [caf6407](https://github.com/notakshayp/rakt/commit/caf6407a1ea338ae86847a0972311085cc4f3a2e) using the commands above. Run `blood run prism.mossfall --release` in each export. At 2d52c34, each mesh preparation wrote its indices, so calculate `4 * upload_index_reads + retained_index_bytes` from its report. The updated report counts writes directly in `generated_index_bytes` and confirms the original count in the full-build control `full_generated_index_bytes`. Compare the two `prism-results/mossfall` directories with `diff -r`.

| Native Linux x86-64, 1,080 ticks | Regenerate indices | Generate vertices only on reuse |
| --- | ---: | ---: |
| Packed indices generated | 26,050,896 B | 6,162,768 B |
| Packed mesh data submitted | 60,406,928 B | 60,406,928 B |
| Vertex-only submissions | 2,158 | 2,158 |

All 49 CPU PNGs, six pose records, both digests and the cue at tick 825 matched. The CPU count measures writes to the game staging buffer. Foreground Metal rendering and frame pacing require the device run below.

## Verify display receipts

The automatic walk writes `prism-results/mossfall/display-attempts.json` after the timed loop and both final receipts. It contains 1,080 observations with frame and simulation tick, monotonic input and display samples, focus, and submission, acquire, wait and GPU durations. The walk report includes the hash of the exact bytes as `display_receipt` and records peak RSS before writing.

The Metal benchmark reads at most 512 KiB, matches the file to the fresh walk report, verifies ticks 0 through 1,079 and recomputes the full `display` summary using the existing 30-frame warmup and the reported RSS. It copies matched receipts to `mossfall-display-attempts.json` beside the benchmark report. A complete, recomputed measurement can miss the display budget.

On Linux, run `blood test --engine native --release --show-output -k 'Mossfall display receipts'`. The **Mossfall display receipts** benchmark runs the same synthetic control. It accepts 1,080 observations that produce 1,049 intervals and a p95 of 40,000 µs. It rejects a claimed p95 of 33,000 µs, stale receipt bytes and a skipped simulation tick. These are verifier checks. Actual rendering and pacing still require the foreground Apple Silicon run.

## Run the Apple silicon build

The shared device check is `blood run rakt.bench -- --metal`. For manual control, continue in the exported directory on a Mac with a graphical session.

```sh
test "$(uname -sm)" = "Darwin arm64"
app=Mossfall.app/Contents
mkdir -p "$app/MacOS" "$app/Resources"
cp prism/Info.plist "$app/"
cp kit/platform/scene.metal ember.wav "$app/Resources/"
blood build prism.main -o "$app/MacOS/prism"
echo play > "$app/Resources/mossfall.txt"
codesign --force --sign - Mossfall.app
codesign --verify --strict Mossfall.app
open -n -W Mossfall.app
```

The app checks for the native arm64 executable produced by this build before opening Cocoa. The app starts on the automatic path. W and S step along the route, A and D turn and Space toggles the lamp when in reach. Any of those keys takes control. R clears the manual turn and resumes the route. If you stepped past the encounter without interacting, R returns to the encounter. A successful manual interaction consumes the automatic cue. Repeated Space events are ignored. Escape exits. The manual session ends after six minutes. The recording is the existing [Ember effect](evidence/ember.wav).

To switch modes change the marker, sign again and reopen. Check `prism-results/mossfall-<mode>.json` for a fresh success report. The app uses the same resident scene renderer in each mode.

* `proof` captures six pairs with culling enabled and disabled, checks the planned draw counts and records the replay digest. The comparison is between two Metal submissions at each pose. Each pose also produces a clear control, `before-<tick>.png`, with sky and weather disabled. At tick 825 a separate upward view saves the legacy sky, noon and midnight in `sky-*-825.png`. The noon and midnight center pixels must match the CPU sky within one code value per channel. The three captures happen outside the timed walk.

  The shared benchmark decodes the lamp-off image at tick 825 and requires a change in at least one RGB channel from the lit image at the same tick. The inspection pair is 320 × 180. The CPU reference and Metal pairs are 1280 × 720. A change in PNG encoding or alpha alone fails this check. The sky archive also decodes the three 320 × 180 images, compares noon and midnight to the legacy sky and checks the two center colors against the CPU at 27.5 seconds. The archive reader caps each small file at 256 KiB and each large file at 4 MiB.
* `walk` plays the automatic route in a window and fires the sound. It records work time including synchronization, completion intervals, GPU timing and peak RSS. The separate `display` summary uses Metal presentation timestamps, with at most two retained drawables and a 100 ms deadline per receipt. Waiting can slow the next frame. Manual play uses the original input path without sampling.

  The first 30 frames are warmup. The clock order check spans the entire capture, including any received warmup timestamps. The reported intervals exclude warmup. Display samples 1 through 1,050 correspond to ticks 30 through 1,079. A complete measurement needs 1,049 consecutive intervals and all 1,050 focus, input and GPU samples. Read `display.interval` for p50, p95, p99 and the maximum in microseconds, `display.input` for input sampling to presentation, and `display.missed_30` for intervals over 33,333 µs. A complete measurement can miss the target. Check `display.target_30` separately. The 30 Hz walk cannot establish 60 Hz throughput.
* `film` writes 1,080 fixed-step frames and a 36-second `route.wav` in `prism-results/mossfall/`. To mux the sample-aligned cue after a successful capture, run the command below. This is an offline export.
* `play` accepts input. The gameplay digest can diverge from the automatic route.

```sh
ffmpeg -framerate 30 -start_number 0 -i prism-results/mossfall/frame-%d.png -i prism-results/mossfall/route.wav -map_metadata -1 -c:v libx264 -pix_fmt yuv420p -c:a aac -t 36 Mossfall.mp4
```

The automated hardware pass requires a fresh gameplay digest match, six paired images, the cue at tick 825 and 1,080 GPU timings. The Metal capture, display pacing and M5 budget remain unverified here. Read the five entries of `warm_work_and_encodes` in order as work, shadow encoding, reflection encoding, camera encoding and resolve encoding. Rank the final four by p95 to find the most expensive CPU encoder. The GPU timing covers a whole frame. The fixture uses procedural moving geometry and a finite point light. Skinned facial animation, layered surface detail and temporal antialiasing still need integrated hardware evidence for [#3](https://github.com/notakshayp/rakt/issues/3).
