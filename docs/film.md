# Resume a film export

Prism films two crystal islands with a hard cut halfway through a one-second sequence. The first island emits 48 sparks shortly before the cut. A second burst starts during the next shot's pre-roll. The renderer sees one island, prefetches the next two frames ahead and releases the first on the cut. Six other islands stay unloaded.

Run `blood run rakt.bench` from a clean checkout for the portable check or add `-- --metal` on an Apple Silicon desktop to repeat it with Metal. The suite opens the standalone [Prism package](../examples/consumer/prism/film.blood) and records **Shot export** in the [shared report](benchmarks.md).

## Export only the missing frames

Use the [standalone SDK instructions](visibility.md) through `cd "$root"`. Run these commands there.

```sh
blood run prism.film
blood run prism.film -- 24 0 7
blood run prism.film -- 24 7 17
blood run prism.film -- 24 17 24
cmp prism-results/cpu-24/frame-00000012.png prism-results/cpu-24-range/frame-00000012.png
```

The first command renders entire sequences at 24 and 30 fps, then starts cold at frame 7 or 10 respectively. It compares ten resumed frames at each rate with the full run. The next three commands assemble a separate copy from adjacent half-open intervals. The final comparison should exit successfully with no output.

For Metal, package the SDK's Prism executable using the [Mac build guide](metal-consumer.md). Before signing, put `yes` in `Prism.app/Contents/Resources/film-check.txt` and include `prism/prism.metal` as a resource. Launch the app and open `prism-results/film.json`. The [Metal route](../examples/consumer/prism/film_gpu.blood) creates a fresh renderer for each resumed segment. The [CPU route](../examples/consumer/prism/film_cpu.blood) shades the same mesh more simply. Each backend compares against its own uninterrupted output.

## Public contract

1. Set up a [`rakt.film.Sequence`](../engine/film.blood) with the frame clock, resolution, source identity and cuts in increasing frame order starting at zero. Include the renderer and asset revision in `source`. Give each cut two cameras, a linear exposure multiplier, pre-roll in simulation ticks and fixed inclusive detail bounds. The camera path linearly interpolates eye, unwrapped yaw and pitch, focal length and near distance over the shot. The optional far distance bounds asset selection.
2. Call `rakt.film.select(move plan,first,end)` and pass the result to [`rakt.film.start`](../engine/film_export.blood) with an output folder. Use one writer per folder. A changed plan or source identity cannot resume an existing export. Keep timing and encoding settings separate from the live game's frame budget.
3. For each `rakt.film.sample(writer)`, clear simulation and temporal history when `reset` is true. Advance fixed updates in `[from_tick,tick)`. A cold start replays from the beginning of the current shot's pre-roll. Time spent reconstructing state grows with the position within that shot. No earlier frames need rendering.
4. Pass all asset bounds to `rakt.film.demands`. Draw the `visible` IDs at the current sample's lens and use `prefetch` to warm assets visible at the first sample of upcoming frames. This query uses the full sequence even for a short range. The default horizon is one frame. Applications own asset loading and apply the shot's detail bounds to their content.
5. Supply top-down sRGB words and any auxiliary pass to `rakt.film.submit` with measured render time in nanoseconds. One closed-shutter sample is the default. Up to 16 midpoint samples can cover a 1–360° shutter. Samples stay inside the frame. The exporter averages light before applying exposure and converting back to sRGB. It keeps one frame of accumulation and returns a cost record when the last sample commits.

The CPU rasterizer converts reciprocal depth to centimetres. Metal uses `rakt.mac.capture_indexed_words` to read one BGRA8 target as `0xAARRGGBB` words. Prism's [shader](../examples/consumer/prism/prism.metal) selects an extra pass with a time parameter of −1. Each auxiliary word holds an 8-bit coverage value, 8-bit surface ID and 16-bit forward depth in centimetres, high byte first. This pass shares geometry and depth testing with the color pass.

## Output and measurements

The directory-level `manifest.json` records the source, shots, clocks, raster, color space and enabled channels. Each frame uses eight decimal digits starting at zero.

| File suffix | Contents |
| --- | --- |
| `.png` | 8-bit sRGB composited color including the sky |
| `-alpha.png` | Optional 8-bit grayscale coverage matte, averaged over the shutter |
| `-depth.png` | Optional 16-bit grayscale forward distance in cm, saturated at 65,535 with zero reserved for the background |
| `-ids.png` | Optional 8-bit grayscale surface ID, zero for the background |
| `.json` | Completion marker with absolute frame, shot index, last sample's simulation tick and half-open audio sample interval |

Discrete IDs and depth use the middle shutter sample, choosing the later one for even counts. The audio clock uses integer frame boundaries at 48 kHz by default and stays continuous across cuts. The exporter writes no sound. Each PNG is replaced atomically. A missing frame marker indicates interrupted output and the frame can be rendered again.

The check compares 80 PNGs, 20 completion markers and both manifests. It also requires visible sparks and a no-spark control, a prefetch, two reset events per resumed range and at most two loaded islands. The JSON report records the resumed frames' render times including preparation and readback, output times including accumulation and file writes, and process peak resident memory. Peak RSS includes earlier work in the same process and excludes separate GPU allocation accounting. These are offline measurements at 320 × 180 with two shutter samples per frame. They do not estimate interactive frame rate.

## Measured export

[Watch both shots](evidence/film.mp4) · [Per-frame timings](evidence/film.json) · [24 fps manifest](evidence/film-manifest.json)

| Before the cut, frame 11 | After the cut, resumed frame 12 |
| --- | --- |
| ![The first crystal releases sparks over the stairway](evidence/film-before.png) | ![The new island from a closer angle, with pre-rolled sparks](evidence/film-after.png) |

On [c854987](https://github.com/notakshayp/rakt/commit/c854987f307fba8b320727f546e88c86792cb79b), both the portable and Metal checks matched all 80 PNGs and 20 frame markers per backend. The 24 fps range showed sparks in seven of its ten frames. The 30 fps range showed them in eight. Each loaded two of eight islands at peak.

| Backend | Output rate | Mean render per resumed frame | Mean accumulation and output per frame | Process peak RSS |
| --- | ---: | ---: | ---: | ---: |
| CPU | 24 fps | 4.135 ms | 9.857 ms | 17,367,040 B |
| CPU | 30 fps | 4.502 ms | 12.669 ms | 17,367,040 B |
| Metal | 24 fps | 5.360 ms | 3.981 ms | 28,573,696 B |
| Metal | 30 fps | 5.180 ms | 3.919 ms | 28,573,696 B |

The peak is for both frame rates in each process. The Metal route includes two synchronized draws and readbacks for each shutter sample. The portable check uses different shading. These short runs establish repeatable output, with no speed comparison between backends.
