# Last Light

[Sunset with sound](evidence/last-light.mp4) · [Night with sound](evidence/last-light-night.mp4) · [Headless course](evidence/signal-route.json) · [Capture report](evidence/signal-film.json) · [Windows](windows.md)

Run `./rakt play` or `./rakt play signal` from the project on an Apple Silicon Mac with Metal. Click in the window, then drag with the left button or hold the arrows to look around. **C** faces the bow. **N** switches lighting. Tap **D** briefly to line up with the beacon, hold **W** to accelerate and release it to coast. **S** reverses and **A** turns left. Press **Space** inside six metres. Once the lamp changes, you can still look around. **R** restarts at sunset. **Esc** quits. The title shows distance and the next action. Switching away stops the sound and clears held controls.

On Windows x64, `.\rakt.exe play` runs the checkout on Direct3D 12 and `blood run rakt.windows` builds a separate player. Keyboard and mouse work the same way and an XInput controller is supported. See [Windows](windows.md#the-root-command).

## One course, two skies

[Boat logic](../games/signal/course.blood) runs at 60 Hz. The pilot holds right for 13 ticks and forward for 289, then triggers the rescue on tick 390. It never sets a camera pose. Drag, arrow look and night mode are independent of steering. A 4.5 m exclusion radius keeps the camera clear of the buoy.

| Sunset | Night |
| --- | --- |
| ![Departure](evidence/signal-0.png) | ![Lighthouse beam](evidence/signal-night-0.png) |
| ![Response on tick 390](evidence/signal-390.png) | ![Response under moonlight](evidence/signal-night-390.png) |

The [unanswered signal](evidence/signal-off-390.png) uses the same camera and instant as the lower left image. The [shore frame](evidence/signal-shore.png) uses a separate fixed viewpoint to make pine silhouettes, rocks and fading wave detail easier to inspect. The [24 kHz mono mix](../games/signal/sound.blood) places the two-note reply at sample 156,000, frame 156 of the 24 fps video.

Run `./rakt scenario run signal --json` on any platform (`.\rakt.exe` on Windows) or call the MCP tool `signal_inspect` with `{}`. Both simulate 480 ticks and return six checkpoints in centimetres. Expect 450 cm at tick 389 with `rescued=false` and at tick 390 with `rescued=true`. This tool performs no shader compilation and leaves the current session alone. Interactive MCP steering, tape recording and arbitrary camera capture are still open for this scene.

## What the GPU does

The [Metal shader](../games/signal/signal.metal) and its [HLSL counterpart](../games/signal/signal.hlsl) use one indexed full-screen triangle. They intersect a procedural wave field and trace local shapes for the buoy, headland, lighthouse and near trees. The buoy follows the same four waves as the surface. Its tilted base extends below the water. Foam breaks up with the distance to the hull and wave crests. Fine ripples and bubbles fade as their footprint falls below a pixel.

At night, rays outside the lighthouse beam's bounding cylinder skip the mist work. The remaining rays stop at the nearest surface and use ten samples, with light fading out by 148 m. This approximates single scattering. Water highlights and moving light patterns approximate reflection and refraction. Horizon intersections can miss thin crests. The scene has no underwater caustic solver, fluid simulation, imported material maps or general mesh LOD.

## GPU measurements

These are Metal results. Windows timings belong to the [shared suite](benchmarks.md) and use a different method, so do not compare the two directly.

One Apple Silicon run at 1280 × 720. Each pose renders sunset then night. These are command-buffer execution times from Metal timestamps. Nearest-rank percentiles exclude unavailable zero readings. There was no separate warm-up. Extra stills, CPU simulation, readback, PNG encoding and display scheduling are outside these samples.

| Mode and raw microseconds | Valid frames | Median | p95 | p99 | Peak |
| --- | ---: | ---: | ---: | ---: | ---: |
| [Sunset](evidence/signal-gpu.json) | 192 | 13.489 ms | 17.011 ms | 19.341 ms | 20.098 ms |
| [Night](evidence/signal-night-gpu.json) | 192 | 14.455 ms | 18.602 ms | 21.273 ms | 22.910 ms |

The p95 difference of 1.591 ms covers the entire lighting change. Isolating the beam would require a separate night run with scattering disabled. Live display cadence is unmeasured for this scene. See [courtyard pacing](platforms.md#courtyard-frame-pacing) for a different workload.

## Reproduce

These steps need a Mac, and `rakt.signal_game` is the Mac app only. For Windows use the [release builder](windows.md#build-and-play-last-light) and `LastLight.exe --capture DIR`.

From a clean checkout, build a local app. Skip the line that writes `film.txt` for interactive play, or use `stills.txt` instead for only the paired checkpoints and controls. A film run writes hundreds of PNGs next to the bundle.

```sh
mkdir -p out/Signal.app/Contents/MacOS out/Signal.app/Contents/Resources
cp games/signal/Info.plist out/Signal.app/Contents/
cp games/signal/signal.metal out/Signal.app/Contents/Resources/
blood build rakt.signal_game -o out/Signal.app/Contents/MacOS/signal
echo yes > out/Signal.app/Contents/Resources/film.txt
codesign --force --sign - out/Signal.app
codesign --verify --strict out/Signal.app
open -W out/Signal.app
cat out/signal-results/report.json
```

Expect `ok=true`, `frames=192`, `night=true` and `rescue_tick=390` in film mode. The capture checks for motion and for distinct night and rescue controls. PNG checksums describe one run and can differ between GPUs. To encode the two clips with FFmpeg, use the following commands.

```sh
blood build rakt.signal.score -o out/score
(cd out && ./score)
for mode in frame night; do
  ffmpeg -framerate 24 -i "out/signal-results/$mode-%d.png" -i out/signal.wav \
    -map_metadata -1 -c:v libx264 -pix_fmt yuv420p -threads 4 -preset medium \
    -crf 19 -maxrate 9200k -bufsize 12000k -c:a aac -b:a 112k \
    -movflags +faststart -shortest "out/last-light-$mode.mp4"
done
```
