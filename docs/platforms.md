# Host record

2026-12-23 · M0 · macOS 27.2.1 arm64, Xcode SDK 27.3, Apple Clang 21.0.0.
[Anomaly 0.0.19](https://github.com/anomalyco/blood/releases/tag/v0.0.19) at 2d107f137191b2c89b36998034017627a48fbf34 reports compiler 54f5e63e, store c0ae8ad1.
The official macos-arm64 archive matched SHA-256
`7cbb55dae59d7224e2d1fb1c6a204a4d360105c258f7a8a0e463637ced922128`.
Extract into an empty directory and add that directory to PATH. Keep std-store beside blood. The executable is ad-hoc signed. Respect local security policy.

| Path | Result | Evidence |
| --- | --- | --- |
| Compiler, native CLI | tested | blood new, test, build and run. Disposable assertion 3u64 == 4 failed with exit 1, corrected equality passed. |
| Darwin ABI | runs | Direct getpid and pthread_main_np calls returned a positive PID and main thread status 1. |
| Web | blocked | Minimal wasm32-unknown-unknown build failed at link with “could not start wasm-ld”. |
| Windows x64, Last Light, CPU games and CLI | tested | [Added 2026-12-30](#windows-x64--2026-12-30). The table there gives the state of each part. |
| Mobile, audio callback | planned | No verified consumer builds |

Planned means untried. Blocked means an observed obstacle. Compiles means a successful build. Runs means observed execution. Tested means specific checks passed. Supported requires ongoing regression coverage. Blood has profile and bench, with no standalone source formatter listed by this release.

## Headless target

On the M0 host `blood build rakt.run.headless.main --target x86_64-unknown-linux-gnu --emit ir -o out/linux-headless` produced LLVM IR without Objective-C calls. The alternate entry restricts discovery to commands that work without a window. A [native x86-64 runner](https://github.com/notakshayp/rakt/actions/runs/51355302836/job/158661156219) tested simulation, PNG, MCP and CLI parity at 1b7caf8. Linux windowing is unimplemented. The CI matrix pins the Linux x86-64 archive to SHA-256 `1ed9c1a22f26a5de04901a0cd2ac4e5dc86fc74dc1151231d30cc01f88a1b9c8`.

## Windows x64 · 2026-12-30

Windows 11 build 26300 · AMD Radeon RX 9060 XT and integrated AMD Radeon Graphics · driver 32.0.21030.2001 · LLVM 21.1.8.

Blood 0.0.19 has no Windows archive. The compiler was built from the tagged source and reports `blood 0.0.19` with store `c0ae8ad1`. [Windows](windows.md) has the steps, the controls and the package contents.

| Path | Result | Scope |
| --- | --- | --- |
| Last Light | tested | Direct3D 12 player with cooked shaders, fixed replay, captures, resize, minimize and a forced device loss |
| Scene and compute | tested | [Coast scene](windows-scene.md), instance selection, indirect draw and culling compared with the CPU on both adapters |
| Window and keyboard, mouse | tested | Automated Win32 events |
| Sound | tested | Silent samples through WinMM. Audible output was not recorded |
| Headless CLI | tested | `rakt.headless` with replays, captures and MCP transcripts |
| Root command | tested | `rakt.main` with `policy`, `doctor` and `d3d12`. The probe read back three triangles on the Radeon RX 9060 XT and left no device reference |
| Replay and capture | tested | Three recordings verified. Three captured pictures equal the references byte for byte |
| `play ember`, `gate`, `broken`, `bell`, `silent` | tested | CPU drawing. Each muted `--smoke` run presented 60 pictures and resized twice |
| `watch` | tested | The same window check with the Ember, Gate and Fourth Bell recordings. The [live Ember window](windows.md#replay-and-capture) matched all 518,400 reference pixels after a note and rewind |
| Keys, notes, takeover and captures in these windows | tested | Automated key events on a muted test build. Recording protection included alternate paths and hard links |
| `mcp --visible` | tested | Gate through pipes and a file, takeover, notes and replies, minimize, restore, a stalled reader and exit on closed input |
| `play signal` from the checkout | tested | The Direct3D 12 window switched to night and presented 21 of 21 frames. No device references remained after close |
| `arcade`, `lookout_game`, `viewer` | tested | All three launched from a separate folder with spaces and non-ASCII characters. Their import tables exclude Direct3D, the shader compiler and process pipes |
| Controller, Direct3D 12 debug layer | skipped | No controller connected and no debug layer installed |
| Metal checks, app bundles | macOS only | They link AppKit and Metal |

These checks cover one Windows 11 PC. Windows 10, other graphics vendors and audible playback need separate validation. See the [Windows commands](windows.md#the-root-command) and the [benchmark procedure](benchmarks.md#windows-desktop).

## Native first light · 2026-12-23

On the M0 host, direct Blood bindings reached AppKit, Foundation and the Objective-C runtime. The disposable NSRect argument probe emitted a pointer in LLVM IR for a by-value record and produced invalid frame dimensions. On arm64 the binding passes the homogeneous coordinates in four double argument registers. No C glue is linked. Do not assume that workaround is portable.

The standalone application was launched outside the repository. Manual input collected a spark, paused at tick 47, stepped to 48, pinned a bookmark, resized from 1920 × 1144 to 1276 × 782 including title bar and exited with Escape. Terminal-launched sandbox probes logged unavailable macOS services and could present without keyboard focus. The standalone app received focus. The CPU path and the visible MCP capture agreed on the exact PNG at tick 40. No GPU or real-time audio callback claims. The game uses precomputed Blood PCM with NSSound for playback. Output audibility and streaming remain unverified.

## Courtyard

The CPU reference path is portable. On Apple Silicon the courtyard also supports Metal. H changes the internal resolution of the active backend. M switches backends where available. Windows draws the courtyard on the CPU only. MCP keeps a 320 × 180 frame for reproducible pixel queries. The macOS binding adds the NSSound `setVolume:` selector through `objc_msgSend`. The bell uses mono attenuation and one fixed shelter region. It has no stereo positioning or geometric audio ray tracing. The 1280 × 720 movie uses offline replay capture with the 24 kHz mono WAV. Live speaker output was not independently recorded.

## Apple Silicon Metal readback

An ad-hoc signed local QA app reached the default device, compiled the [four shader functions](../platform/probe.metal), submitted a triangle three times, waited for completion and checked both an inside and outside pixel. [Result transcribed from the app](evidence/metal.json). The targets were shared RGBA8Unorm textures sized 64 × 64, 256 × 144 and 64 × 64. Each target was destroyed after its samples. A solid red clear fails the corner check.

The same app submitted 50,787 triangles from the courtyard at spawn. The binding uses `newBufferWithBytes:length:options:` to upload 20 bytes per vertex, then `setVertexBuffer:offset:atIndex:` to bind the stream. A Depth32Float attachment uses greater-than with a zero clear. The fragment shader writes base RGB and the surface ID into RGBA8Unorm. Blood reads back 180 rows of 320 pixels with `getBytes:bytesPerRow:fromRegion:mipmapLevel:`. It checks the nearest surface identified by depth testing, without comparing floating-point depth values.

| Spawn view | Matches out of 53,706 CPU geometry pixels | Required |
| --- | ---: | ---: |
| Surface ID | 53,695 | ≥ 99% |
| Surface ID and base RGB | 53,667 | ≥ 97% |

The pass also requires at least 30,000 reference pixels and bell ID 3 at (124, 65). Pixels with CPU ID zero are excluded. This checks one camera before weather, glow and reflections. It does not measure frame rate.

`./rakt doctor --json` reports device availability in this process. `./rakt metal --json` additionally compiles the local probe and checks GPU output. Run it at the root of a trusted checkout. A missing device or failed draw returns 1. In the restricted terminal the framework returned no device. The separately launched native app completed all draws. The game decides separately at launch. Hosted builds check Metal compilation bindings and packaging only. Sustained performance and Intel Mac support remain unverified.

To reproduce the native check after creating `out/rakt.icns` with the [packaging steps](status.md), run the following.

```sh
mkdir -p out/MetalCheck.app/Contents/MacOS out/MetalCheck.app/Contents/Resources
cp platform/MetalCheck.plist out/MetalCheck.app/Contents/Info.plist
cp platform/probe.metal out/rakt.icns out/MetalCheck.app/Contents/Resources/
blood build rakt.run.probe.main -o out/MetalCheck.app/Contents/MacOS/metalcheck
codesign --force --sign - out/MetalCheck.app
codesign --verify --strict out/MetalCheck.app
open out/MetalCheck.app
```

The [binding](../platform/metal.blood) uses Metal and the Objective-C runtime directly. On Darwin arm64 the 48-byte MTLRegion crosses the ABI indirectly. The one-pixel read uses a 4-byte buffer, a stride of 4 and a 1 × 1 × 1 region. The probe is an explicit local operation. It is absent from the MCP tools.

## Live Metal courtyard

From a trusted checkout, run `blood build -o rakt` and `./rakt play bell`. On macOS, play and watch load the courtyard shader from the checkout. Packaged games read a bundled resource. MCP never compiles a project shader. The window title reports the active renderer. M switches between CPU at 320 × 180 and Metal at 1280 × 720. H switches their detail modes to 640 × 360 and 1920 × 1080 respectively. The drawable matches the Metal scene resolution and the view scales with the window. F pauses for a CPU lens capture. Use `--cpu` with play or watch for the software path.

The native test switched from Metal to CPU and back, selected 1080p, entered and exited lens mode, restored 720p and quit. The paused HUD showed tick 69 before and after. The [matched captures](evidence/renderer.html) use seed 7, tick zero, 1280 × 720 and the same starting camera. A [separate camera sweep](detail.md) tests level selection. The scene still uses fixed mesh detail.

### Reproduce the indexed draw

```sh
mkdir -p out
blood build rakt.run.measure_indices.main -o out/index-test
./out/index-test
```

The 62,621 static triangles expand to 187,863 corners. The indexed draw uses 126,037 unique 16-byte vertices and 187,863 four-byte indices. Combined size falls from 3,005,808 to 2,768,044 bytes. The command reconstructs every original vertex in order.

### Measure per-frame mesh uploads

The bridge, waterfall surface, cliffs, two roofs, bell frame and garlands now stay in the static buffers. The material animates the cascade. The birds, gate panels, sun emblem, bell and ribbons use the changing stream.

```sh
./rakt scenario run panorama --json --record
blood build rakt.run.measure_stream.main -o out/stream
./out/stream
```

[Three CPU runs per revision and paired offscreen samples](evidence/stream.json) use the same seed and camera path, 30 steps per run from tick 1 at 18-tick intervals. To reproduce the baseline, copy just [qa_stream.blood](../qa_stream.blood) to an isolated checkout of [bb581c0](https://github.com/notakshayp/rakt/commit/bb581c0) and run the same commands there.

| Measure | Before | After |
| --- | ---: | ---: |
| GPU geometry kept between frames | 1,994,128 B | 2,768,044 B |
| Mean per-frame geometry upload | 1,042,569 B | 222,297 B |
| CPU mesh generation p50, three runs | 328, 320, 318 µs | 188, 97, 103 µs |
| Offscreen render p50 | 3.816 ms | 2.947 ms |
| Offscreen render p95 | 6.525 ms | 7.429 ms |

The change trades 773,916 extra resident bytes for 820,272 fewer bytes uploaded per sampled frame. The byte count covers the mesh alone. Timing varied and p95 rose in this pair. Live performance requires a longer trial. The six PNGs matched byte for byte at ticks 0, 105, 295, 324, 386 and 516. A test also compares triangle fingerprints at three gate states. CPU and Metal use different shading.

### Reproduce the offscreen capture

Build the CLI and icon as in [the package steps](status.md#package-a-local-game-and-viewer). Use a writable checkout on an Apple Silicon Mac with an available Metal device.

```sh
./rakt scenario run panorama --json --record
./rakt audio out/panorama.rkt
mkdir -p out/RidgeCheck.app/Contents/MacOS out/RidgeCheck.app/Contents/Resources
cp platform/RidgeCheck.plist out/RidgeCheck.app/Contents/Info.plist
cp games/ridge.metal out/panorama.rkt out/rakt.icns out/RidgeCheck.app/Contents/Resources/
blood build rakt.run.inspect_walk.main -o out/RidgeCheck.app/Contents/MacOS/ridgecheck
echo yes > out/RidgeCheck.app/Contents/Resources/film.txt
codesign --force --sign - out/RidgeCheck.app
codesign --verify --strict out/RidgeCheck.app
open -W out/RidgeCheck.app
cat out/metal-frames/report.json
```

RidgeCheck writes six stills and, with the optional film flag above, 271 PNGs from ticks 0 to 540 in steps of two. Remove the flag file before signing for a stills-only run. Wait for `ok:true` and a fresh report. Encode the fixed-step [walk with sound](evidence/metal.mp4) with FFmpeg after a successful run.

```sh
ffmpeg -hide_banner -loglevel error -y -framerate 30 -i out/metal-frames/frame-%d.png -i out/bell.wav -vf 'tpad=stop_mode=clone:stop_duration=0.5' -shortest -pix_fmt yuv420p -c:v libx264 -threads 4 -crf 21 -maxrate 4800k -bufsize 4800k -preset medium -c:a aac -b:a 96k -movflags +faststart -t 9.5 out/metal.mp4
```

The [original capture log](evidence/gpu.json), recorded before the scenery optimization, covers 30 offscreen submissions after four warmups, one every 18 ticks from tick 1. Nearest-rank p50, p95 and p99 were **5.174, 7.076 and 7.359 ms**. Timing includes dynamic geometry, command encoding and waiting for completion. It excludes simulation, readback, PNG encoding, presentation and display scheduling. The film run also renders intervening even ticks. These samples cannot establish a live frame-rate budget. The [longer benchmark](https://github.com/notakshayp/rakt/issues/3) still needs per-pass costs, a focused-window trace and a character route.

The readback binding passes a one-row slice to `getBytes:bytesPerRow:fromRegion:mipmapLevel:`. Its byte count becomes the stride. At 1280 pixels that is 5,120 bytes. A regression test rejects a whole-image stride. The capture entry point needs no window. A missing device produces `no_metal_device` and exits with code 1.

## Courtyard frame pacing

In the Metal courtyard press V to toggle display synchronization. The default is on. Turning it off permits tearing. The live loop now sleeps according to the next tick and skips redundant drawable size changes.

The [probe](../platform/pace.blood) warms up for 120 frames, then drives four 540-tick walks at 1280 × 720, targeting 60 submissions per second. It times completion intervals, including pacing and waiting for a drawable. It does no audio, capture or readback. The end of every walk checks the bell, gate and shelter ticks.

| Run | Elapsed | Interval p95 | Drawable wait p95 | GPU p95 | Intervals over 33.3 ms | Focused frames |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| [Sync on](evidence/courtyard-sync.json) | 67.900 s | 49.421 ms | 43.050 ms | 5.905 ms | 922 | 327 / 2,160 |
| [Game paced, sync off](evidence/courtyard-paced.json) | 36.219 s | 20.775 ms | 0.918 ms | 7.806 ms | 8 | 61 / 2,160 |

The longest game-paced interval was 122.698 ms. Both windows spent most of the run unfocused. These measurements describe command completion under different desktop conditions. They cannot establish display FPS, input latency or causality. Peak sampled Metal allocations were 29,999,104 and 30,474,240 bytes respectively. The JSON preserves raw microseconds in submission order and uses nearest ranks for positive samples.

Use the RidgeCheck bundle above. Before signing, write `yes` or `paced` into `out/RidgeCheck.app/Contents/Resources/live.txt`. Sign the bundle again, launch it and save `out/metal-frames/live.json` before repeating with the other mode. Removing the file and re-signing restores the capture mode.

The Blood adapter calls `objc_msgSend` for `setDisplaySyncEnabled:`, `displaySyncEnabled`, `GPUStartTime`, `GPUEndTime`, `currentAllocatedSize` and the pointer deltas `deltaX` and `deltaY`. The [Last Light](last-light.md) clips use the same command timestamps offscreen.
