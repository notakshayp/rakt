# Cook level shaders before play

The [Prism inspection route](../examples/consumer/prism/cook_programs.blood) has two common surface passes, a missing material and an over-budget pass. [Harbor](../examples/consumer/shadecheck/harbor.blood) runs the same requests on Vulkan. A ferry moves two pixels per tick even when the renderer has to use the fallback.

| Loading | First run, tick 4 | Installed, tick 4 | Installed, tick 17 |
| --- | --- | --- | --- |
| ![Stand-in showing the harbor](evidence/harbor-standin.png) | ![Sunset on a cold start](evidence/harbor-cold.png) | ![Sunset with the full package](evidence/harbor-installed.png) | ![The second pass at night](evidence/harbor-night.png) |

[Watch both 120-tick runs together](evidence/harbor-startup.mp4). The four-second replay plays captured frames at 30 Hz. The timing samples come from the renderer.

## Run the independent game

Use Anomaly Blood 0.0.19. From a clean checkout, export the game and the public kit. The game has its own workspace and does not link the root application.

```sh
set -e
stage=$(mktemp -d)
git archive HEAD examples/consumer | tar -xf - -C "$stage"
root="$stage/examples/consumer"
git archive HEAD LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal | tar -xf - -C "$root/kit"
cd "$root"
blood check
blood run prism.program_recipe --release
```

The first plan keeps catalog indices `[1,2]`. At each 15-tick boundary expect slots `[1,2,0,0,1,2,0,0]`. Both missing requests occur 30 times. The next cook adds the absent material to the catalog, allows five slots and prioritizes both receipts. Replaying all 120 requests now yields `remaining=0`. Reordering alone cannot make a missing program available.

Use [cook_level](../engine/level_programs.blood) with one `Use` per reachable material and pass, including optional branches. A key must uniquely identify the shader and pipeline state within the renderer ABI. Change the build or ABI when those meanings change. The cooker merges duplicate uses, retaining the highest probability and earliest encounter. It orders by same-build fallback count, probability, tick and original order. It keeps all keys for diagnostics. Use [plan_catalog](../engine/variants.blood) to select only the sources that fit.

Reserve slot zero for an inexpensive shader using the same vertex layout, attachments and bindings. Call `note_miss` only for unresolved game requests. Save the bounded receipts with the build and pass, then supply them to the next cook. Changing quality must leave the simulation tick and camera path unchanged.

## Run on a MacBook Air first

Measure the target on an Apple silicon MacBook Air with the Metal toolchain and desktop available. Use one timed scene at a time. From the repository root run `blood run rakt.bench -- --metal`. Expect **Program archives on Metal** and **Precompiled libraries on Metal** in the [shared report](benchmarks.md). A skip leaves this target unmeasured.

To isolate these rows, run the [cold, warm and guard profiles](variants.md#two-process-comparison) in the export first. Then use the same game bundle.

```sh
blood run prism.cook_libraries --release
for mode in cooked installed; do
    if [ "$mode" = installed ]; then
        mkdir -p Cache.app/Contents/Resources/program-archive
        cp prism-results/program-cooked-cache/pipelines.bin \
           prism-results/program-cooked-cache/pipelines.id \
           Cache.app/Contents/Resources/program-archive/
    fi
    printf '%s' "$mode" > Cache.app/Contents/Resources/program-profile.txt
    codesign --force --sign - Cache.app
    codesign --verify --strict Cache.app
    open -n -W Cache.app
    cat "prism-results/program-$mode.json"
done
```

The cooker [precompiles Metal source](https://developer.apple.com/documentation/metal/building-a-shader-library-by-precompiling-source-files) for the fallback and both retained programs, then reopens and compares their packaged bytes. The renderer uses [newLibraryWithURL:error:](https://developer.apple.com/documentation/metal/mtldevice/makelibrary%28url%3A%29) for installed libraries. An invalid required fallback makes opening fail. A missing optional library can be compiled on the worker. The installed trial requires all three libraries and two strict pipeline archive hits. The cooked trial starts with an empty application archive, warms both states and saves the matching device archive for distribution. Do this on a compatible target before signing the final bundle.

## Run on Vulkan

From the export on Linux, use a Vulkan 1.3 loader, validation layers, a driver and `glslangValidator`. No desktop is required. On Mesa the two optional environment settings below disable the driver's separate disk cache and select two software raster threads. Keep the same settings for all runs.

```sh
export MESA_SHADER_CACHE_DISABLE=true LP_NUM_THREADS=2
blood run shadecheck.main --release -- startup cook
blood run shadecheck.main --release -- startup guard
for mode in cold warm installed; do
    blood run shadecheck.main --release -- startup "$mode" --pictures
done
```

Omit `--pictures` for timings alone. Each process checks the initial stand-in and 120 frames at 320 × 180 against an independent [CPU pixel calculation](../examples/consumer/prism/harbor.blood). At the two unresolved passes the ship keeps moving in the simpler palette. Compare the PNG triplets in `prism-results/harbor` at the same tick. The shared **First shader use on Vulkan** rows report the software device and physical card separately.

| Process | Files and work | Required outcome |
| --- | --- | --- |
| Cook | Compile the vertex shader and three fragments. Write a minimal and a full installation. | Refuse a truncated control and a changed compiler ID. |
| Cold | Ignore local files. Use the minimal install and compile its missing optional shader on a worker while the owner draws the stand-in. | One source build. Save a local cache and copy it into the separate full package after the run. |
| Warm | Use the minimal package plus local binaries. | Restore the local cache and compile no source. |
| Installed | Load all four shaders and the compatible device cache from the full package alone. | Restore the installed cache and compile no source. |

[Pipeline cache](https://docs.vulkan.org/samples/latest/samples/performance/pipeline_cache/README.html) identity includes vendor, device, cache UUID, renderer ABI and program recipe. A restore counts accepted bytes. A hit requires both valid feedback and the application-cache-hit flag. The worker owns its temporary modules. Only the owner submits, saves cache data after joining and destroys the cache. The new Vulkan calls are `vkCreatePipelineCache`, `vkGetPipelineCacheData` and `vkDestroyPipelineCache`.

## Check the loading image

The guard runs in a separate process with no timing assertions. Run `startup guard` after `startup cook` on Vulkan. On Metal use the [guard profile](variants.md#two-process-comparison) with a visible window. Both need at least two workers.

| Expected loading image | Deliberately wrong second draw | Program ready |
| --- | --- | --- |
| ![Ferry waiting at the left](evidence/harbor-standin.png) | ![Ferry moved 64 pixels](evidence/harbor-loading-1.png) | ![Warm colours with the ferry back at the left](evidence/harbor-loading-ready.png) |

The worker signals that it started, then waits for the renderer to finish three loading draws. Both reference images come from before the request. The first and last pending frames must match the original view exactly. The middle draw deliberately moves the ferry from tick 0 to tick 32 on Vulkan or changes the camera on Metal. It must match the alternate reference. After the worker finishes, the original view must use the new material. Both profiles keep this readback out of the startup timing loop.

On Linux with Blood 0.0.19 and llvmpipe the three draws differed from the reference by 0, 1,182 and 0 pixels. The ready image changed all 57,600 pixels. The guard returned `"loading":{"checked":3,"different":1,"first_wrong":1}` with an empty validation stream. [The benchmark](../bench/program_loading.blood) reopens all six PNGs, checks dimensions and recomputes the failed index. It rejects a missing image, a changed count, an incorrect middle frame or either loading view appearing after publication.

Both the live guard and the archive use `rakt.variants.loading_pngs` to compare decoded RGBA. Changing PNG row filters or compression leaves the result unchanged. A 1 × 1 control encodes the same pixel with filters None and Sub. Either encoding is valid for the matching pending draw. Both fail as a supposedly new material. Run `blood test -k "loading evidence" -k "program loading"` at the repository root.

The Vulkan run also submits real work and simulates a fence timeout followed by a failed device idle wait. [The submitter](../examples/consumer/vulkan/draw.blood) retains the resources until the real fence signals or the device is lost. Its error still reaches the caller. The guard checks the new image before reusing the fence for the next draw. A null pipeline fails before recording. Neither failure starts a second wait loop in Harbor.

The [Metal guard](../examples/consumer/prism/loading_metal.blood) copies the 960 × 540 drawable in its presentation command. It compares the published material to an independent capture as well. The Apple build was checked through ARM64 code generation on Linux. Running the guard and measuring the display still require a Mac.

## Bound the work

- Each build accepts up to 65,536 uses, 64 receipts and 1–64 slots including the fallback. Reject a zero build, duplicate receipts for the same active key, zero attempts and probabilities outside the finite interval [0, 1].
- Keep retained source within 8 MiB for this profile. Prism sets a tighter 16 KiB retained-source limit and 1 MiB archive limit. The archive ceiling is 64 MiB including its 128-byte stamp. Each individual [library](../engine/program_files.blood) and its source are capped at 8 MiB. Install only trusted compiler output in an immutable package. Identity and framing checks detect corruption and stale inputs. They do not authenticate a publisher or validate arbitrary shader semantics.
- Measure from renderer setup through the first completed fallback submission (`first_ns`) and through all priming draws (`ready_ns`). Both must be under two seconds. This excludes process launch and offline cooking. A driver can defer native work until a draw, so exercise each real pipeline with the intended bindings before use. Record those three offscreen calls in `prime` and charge them to startup. Keep game time stopped until all are ready.
- Keep every foreground fallback and all 120 gameplay submissions at or below 33,000,000 ns with no foreground compilation. Use selection through submission on Metal, including the presentation call. Report actual display intervals separately. On headless Vulkan include GPU completion and the copy to host memory. Pixel comparisons and PNG output follow each sample. There is no physical display interval on this path. Retain every sample, including misses. More than 4,096 loading samples fails the probe.

## Software reference

[All four trials](evidence/harbor-startup.json) used the release export on Linux x86-64, an EPYC 7763 host with four CPU cores of quota, llvmpipe with LLVM 19.1.7, the Khronos validation layer and the Mesa settings above. The first trial saved images. The other three omitted file output. No validation messages appeared. Each process agreed with the CPU on all 6,969,600 checked pixels. All 120 image triplets were byte-identical.

| Measured in ms | Cold | Warm | Installed |
| --- | ---: | ---: | ---: |
| Median first stand-in | 178.666 | 220.896 | 214.234 |
| Median ready for play | 446.652 | 299.951 | 301.563 |
| Longest time to ready | 588.953 | 351.562 | 341.015 |
| Median worker time | 155.641 | 6.515 | 4.251 |
| Longest loading submission | 13.304 | 6.232 | 6.762 |
| Longest game submission | 18.560 | 43.069 | 17.405 |
| Submissions over 33 ms, loading and game | 0 / 527 | 3 / 484 | 0 / 484 |

Before the priming step, one cold trial spent 61.371 ms in a fallback draw and up to 41.858 ms in play even with pipeline creation on a worker. The new route keeps the first actual use in startup. A headless surface has no display link, so limit loading redraws to 60 Hz and poll the worker between frames. Unpaced stress runs had slow loading submissions as well.

All four cold and installed trials passed. The first two warm trials failed the hard gate at game frame 20 and frames 57–58 respectively, with no source builds and the worker already joined. There is no evidence for assigning those stalls to a compiler. The driver returned only a 32-byte cache header and zero confirmed application-cache hits. These runs demonstrate reuse of compiled shader files. Hardware cache benefits, Metal compilation, presentation intervals and MacBook Air acceptance remain unmeasured.
