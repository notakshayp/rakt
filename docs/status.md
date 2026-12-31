# Verification journal

Start with [Benchmarks and checks](benchmarks.md) for the current suite and results. The entries below describe individual experiments at earlier revisions.

2026-12-23 · macOS 27.2.1 arm64 · SDK 27.3 · Blood 0.0.19

| Revision | Test | Outcome |
| --- | --- | --- |
| [9f8a799](https://github.com/notakshayp/rakt/commit/9f8a799) | M0 clean local checkout | Built, launched and checked contact masks |
| [cc50a3f](https://github.com/notakshayp/rakt/commit/cc50a3f) | First agent | Nine tests and 19 calls matched across two processes |
| [0fed024](https://github.com/notakshayp/rakt/commit/0fed024) · [Clip](evidence/ember.gif) | CPU and native presentation | Thirteen tests, standalone app input, step, resize, shutdown and matched MCP image |

The [first Actions run](https://github.com/notakshayp/rakt/actions/runs/51350738107) expired waiting for a macOS runner. There was no test result. The workflow now splits Linux simulation checks from macOS packaging. On a headless host substitute `blood build rakt.headless -o rakt` and omit the window smoke test.

[Linux x86-64 on 1b7caf8](https://github.com/notakshayp/rakt/actions/runs/51355302836/job/158661156219) passed the portable checks. On macOS, the first Watch build ran 16 tests and both client scripts. In the packaged viewer I paused at tick 45, pinned a note, resized, rewound to 44, took control, flew left to tick 73, reset and watched the original win. The [Watch capture](evidence/watch-44.png) repeats those inputs through the same overlay renderer.

## Separate game package

The [pinned Prism build](metal-consumer.md) passed 25 tests in a fresh workspace with no bundled games. It presented two poses, resized its window and made 240 additional draws on Apple Silicon. Both PNGs and the JSON result matched an independent build. A restricted launch returned `no_metal_device` before window creation. The root now has 52 tests, including the [takeover legend](evidence/takeover.md) and bounds checks for indexed submissions.

## Live Metal and agent diagnostics

A clean Apple Silicon checkout passed 49 tests without cache, the Blood policy, all three external client transcripts and the local macOS packaging checks. The [GPU report](evidence/gpu.json) records the same bell, gate and shelter ticks as the panorama replay. See [reproduction and timing limits](platforms.md#live-metal-courtyard). The client checks all five inspection views including [triangle normals](evidence/normals-bell-0.png) and [sun visibility](evidence/shadow-bell-0.png).

## Gallery checks

Watch and feedback landed in [7ad4224](https://github.com/notakshayp/rakt/commit/7ad4224). The gallery revision adds floor contacts and audio. Twenty Blood tests cover the two drops, hit timing, silence with a broken trigger, mixing and saturation alongside the earlier checks. The complete 60-call client comparison uses 19 gate requests and 41 flight requests. The final image payload is compared to the reference and replaced by a filename in the flight transcript.

```sh
./rakt demo bounce
./rakt demo contacts
./rakt audio fixtures/ember.rkt
./rakt audio fixtures/gate.rkt
./rakt capture fixtures/ember.rkt 145 --film
```

Both drops start at a 100 pixel clearance with gravity of 600 pixels per second squared. Both hit at tick 35 and settle within 312 ticks. The contact lab holds Right for 120 ticks. The player stops at 220 with the broken mask and reaches 272 with the fix. The pressure plate first activates at 30. Each demo exports every third tick. The bounce GIF plays at 20 fps and the contact GIF slows to 10 fps. The media are local Blood outputs encoded with FFmpeg for the README. Sound is an offline reconstruction from the recorded events, with a half-second tail. It contains no microphone or desktop recording.

## Hardware check

The [mesh comparison revision](https://github.com/notakshayp/rakt/commit/4660fc8) passed 35 tests locally and [Linux CI](https://github.com/notakshayp/rakt/actions/runs/51371698283/job/158717987789). The local MetalCheck app [checked three triangle draws and one courtyard view](platforms.md#apple-silicon-metal-readback). At spawn, 11 of 53,706 CPU-covered pixels differed in surface ID and 39 differed in ID or base color. That revision used CPU presentation. The [live Metal courtyard](platforms.md#live-metal-courtyard) adds moving views with wet stone and brass shading.

## Photo mode

37 local tests passed, including lens convergence, pixel reconstruction and light accumulation. On the packaged Mac build I restarted, paused at tick 3, pressed F to focus on the bell and pressed F to return to the same paused tick. The shot is a still. Press F to leave it. Gameplay controls are suspended while it is open. In a visible MCP host use `photo_capture` instead. The test client checked an identical PNG from both transports at tick 0, revision 1. The [comparison](evidence/lens.html) holds camera framing and time constant.

```sh
./rakt photo fixtures/bell.rkt 0 124 65 --pinhole
./rakt photo fixtures/bell.rkt 0 124 65
./rakt photo fixtures/bell.rkt 0 124 65 --hd
cmp out/pinhole-photo-bell-0-124-65.png docs/evidence/pinhole.png
cmp out/photo-bell-0-124-65.png docs/evidence/aperture.png
cmp out/hd-photo-bell-0-124-65.png docs/evidence/focus.png
./rakt photo fixtures/bell.rkt 0 320 65 && exit 11 || test "$?" -eq 2
```

The preview uses 12 samples. Small high-contrast details can show repeated edges at large blur radii. The [HD still](evidence/focus.png) uses 48 samples and renders offline. Both versions include extra geometry for the garland and cord. The wide gameplay view uses simpler forms.

## The Fourth Bell · courtyard

The 2D gallery landed in [4b18502](https://github.com/notakshayp/rakt/commit/4b18502). [e1b8995](https://github.com/notakshayp/rakt/commit/e1b8995) passed [both CI jobs](https://github.com/notakshayp/rakt/actions/runs/51367023551) and adds the [walk with sound](evidence/lookout.mp4), [gate comparison](evidence/bell.html) and [first capture comparison](evidence/lighting.html). A packaged Lookout.app displayed the human shelter finish. The game and Watch smoke runs each presented 60 frames. Shell-driven windows reported no keyboard focus. The packaged game's keyboard focus is separate. The clean-build Lookout app accepted R, H and Up, showed the Space prompt, paused on focus loss and reached shelter after restart, movement and a bell strike. Escape closed it. The smoke path also switches detail midway. Inspect the controls in [the README](../README.md).

The tests cover depth order, near clipping, shadows, frustum bounds, the gate timeline, the bell, audio falloff, picking, undo and restart alongside the earlier tests. The separate client runs 100 calls over each transport (19 gate, 41 flight and 40 courtyard). The [courtyard transcript](evidence/lookout.jsonl) checks a blocked walk, the repair, two exact replay checks, and matching PNG and WAV payloads. The standard route rings at tick 120, opens at 156 and finishes at 336. The panorama adds a look across the gorge. Its corresponding ticks are 300, 336 and 516. The disconnected control must fail at 360.

```sh
./rakt scenario run bell --json --record
./rakt replay fixtures/bell.rkt --verify
./rakt scenario run silent --json --record && exit 11 || test "$?" -eq 1
./rakt capture fixtures/bell.rkt 0 --pass ids
./rakt capture fixtures/bell.rkt 0 --pass depth
./rakt capture fixtures/bell.rkt 0 --pass albedo
./rakt capture out/silent.rkt 176
./rakt capture fixtures/bell.rkt 176
if cmp -s out/silent-176.png out/bell-176.png; then exit 1; fi
./rakt scenario run panorama --json --record
./rakt replay out/panorama.rkt --verify
./rakt capture out/panorama.rkt 105 --hd
./rakt audio out/panorama.rkt
./out/client bell > out/lookout
diff docs/evidence/lookout.jsonl out/lookout
blood build rakt.measure -o out/measure
./out/measure
./rakt play bell --smoke
./rakt watch out/panorama.rkt --smoke
```

Run those after building the tools below. The renderer benchmark samples every eighteenth tick of the panorama starting at tick one. It measures 30 CPU frames per size without AppKit or encoding. In two local runs before shadow mapping and rain rings, the means were 10.6–11.1 ms at 320 × 180 and 27.5–29.0 ms at 640 × 360. The added effects took the means to 16.0–16.2 ms and 38.6–39.0 ms. A subsequent foliage bounds and camera motion pass measured 15.8–16.1 ms and 40.4–40.6 ms. No reliable speedup. Paused and unchanged frames now skip scene rendering. These short samples include system load and are not FPS promises.

For the [local gallery](evidence/index.html), the CPU renderer saved 541 frames in about 138 seconds on Apple Silicon. The WAV peaked at −5.1 dBFS. FFmpeg only encodes the engine output. Produce the panorama audio and tape as above, then run the following before another bell capture reuses the numbered files.

```sh
./rakt capture out/panorama.rkt 540 --hd --film
ffmpeg -hide_banner -loglevel error -y -framerate 60 -i out/hd-bell-%d.png -i out/bell.wav -vf 'fps=30,tpad=stop_mode=clone:stop_duration=0.5' -shortest -pix_fmt yuv420p -c:v libx264 -threads 4 -crf 26 -maxrate 3400k -bufsize 3400k -preset medium -c:a aac -b:a 96k -movflags +faststart out/lookout.mp4
```

The bridge remains scenery. Next, make it traversable, drive delayed footsteps from recorded movement and test a mid-route save. The live Metal path still needs a sustained performance test. The human session is limited to 3,600 ticks before restart. Longer walks need a larger or streamed tape.

## Reproduce from a clean tree

```sh
blood check
blood test
blood build -o rakt
./rakt policy
./rakt doctor --json
./rakt scenario run gate --json --record
./rakt replay out/gate.rkt --verify
./rakt replay fixtures/ember.rkt --verify
./rakt scenario run ember --json
(cd qa && blood build -o ../out/client)
./out/client > out/transcript
diff docs/evidence/investigation.jsonl out/transcript
./out/client ember > out/flight
diff docs/evidence/flight.jsonl out/flight
blood build rakt.mac.example -o out/example
./out/example
cmp out/watch-44.png docs/evidence/watch-44.png
./rakt capture fixtures/gate.rkt 40
cmp out/gate-40.png docs/evidence/gate-40.png
./rakt play gate --smoke
```

The separate client launches both transports, initializes, lists the tools and compares 19 Gate and 41 Ember replies. Gate opens on tick 30. Ember wins on tick 138 in a 145-tick recording. Negative control `./rakt scenario run broken --record --json` must exit 1 at tick 40 with the gate closed. Run `./rakt capture out/broken.rkt 40` and open [the local comparison](evidence/compare.html). Altering tick 9 is covered by a unit test. Blood lint has style advice about copy sizes, capability declarations and flags.

For live PNG verification on macOS use the commands below. [Windows](windows.md#let-an-agent-play-in-a-window) has the PowerShell version. The window exits at EOF. The final response contains a game image. jq and base64 are optional verification tools.

```sh
./rakt mcp --project . --visible < fixtures/visible.jsonl > out/replies
jq -r 'select(.id==7).result.content[0].data' out/replies | base64 -D > out/mcp.png
cmp out/mcp.png out/gate-40.png
```

## Package a local game and viewer

```sh
mkdir -p out/Ember.app/Contents/MacOS out/Ember.app/Contents/Resources
mkdir -p out/Watch.app/Contents/MacOS out/Watch.app/Contents/Resources
cp platform/Info.plist out/Ember.app/Contents/
cp platform/Watch.plist out/Watch.app/Contents/Info.plist
cp fixtures/ember.rkt out/Watch.app/Contents/Resources/demo.rkt
blood build rakt.arcade -o out/Ember.app/Contents/MacOS/ember
blood build rakt.viewer -o out/Watch.app/Contents/MacOS/watch
blood build rakt.brand.mac_icon -o out/pack-icon
./out/pack-icon
cp out/rakt.icns out/Ember.app/Contents/Resources/
cp games/ridge.metal out/rakt.icns out/Watch.app/Contents/Resources/
codesign --force --sign - out/Ember.app
codesign --force --sign - out/Watch.app
codesign --verify --strict out/Ember.app
codesign --verify --strict out/Watch.app
mkdir -p out/Lookout.app/Contents/MacOS out/Lookout.app/Contents/Resources
cp platform/Lookout.plist out/Lookout.app/Contents/Info.plist
cp games/ridge.metal out/rakt.icns out/Lookout.app/Contents/Resources/
blood build rakt.lookout_game -o out/Lookout.app/Contents/MacOS/lookout
codesign --force --sign - out/Lookout.app
codesign --verify --strict out/Lookout.app
open out/Lookout.app
```

On Windows the same three entries [build as unsigned executables](windows.md#build-the-cpu-games-as-programs). The local Mac build uses ad-hoc signing and has no distribution signature or notarization. Run `open out/Watch.app` for offline playback. All three bundles omit developer capture writes. The development CLI is separate. An attachable observer and durable frame references remain open. [Limitations and tests](platforms.md) · [Roadmap](../ROADMAP.md)

## Last Light and sustained Metal runs

The [paired capture](last-light.md) completed 192 frames per lighting mode at 1280 × 720. The read-only course returns six checkpoints and the rescue fires on tick 390. The Mac app accepted arrow look and switched to night while range stayed at 34 m. [Courtyard pacing](platforms.md#courtyard-frame-pacing) covers another 2,160 frames per setting after warm-up.

## Standalone scene rendering · 2026-12-24

On Apple Silicon with Blood 0.0.19 the [resident chunk probe](visibility.md#resident-chunks) at [2328dff](https://github.com/notakshayp/rakt/commit/2328dff5bc614482fa684b9d802fe34484c113f3) matched 40 full-draw references. The [Prism lake](metal-consumer.md#render-a-scene-with-shadows-and-a-reflection) adds an engine-managed resolve. Its [desktop run](evidence/prism-lake.json) matched nine selected and full image pairs, moved a reflected gem without a shadow contribution, presented three frames and restored the capture after resizing. Run `blood run rakt.bench` for portable selection and budget checks. Use `blood run rakt.bench -- --metal` on a Mac desktop for the graphical checks. The targeted scene run leaves sustained pacing and queued submission unmeasured.

## Windows desktop commands · 2026-12-30

Windows 11 x64 with a Radeon RX 9060 XT and Blood 0.0.19. A development build of `rakt.main` passed 22 command checks. The [shared benchmark](benchmarks.md#windows-desktop) adds desktop checks to the portable suite.

| Check | Outcome |
| --- | --- |
| `policy`, `doctor --json`, `d3d12 --json` | Exit 0. Three triangles read back on hardware with no device reference left |
| `replay --verify` for Ember, The Fourth Bell and Gate | Every tick matched |
| `capture` of Gate at tick 40, Ember at 65 and 145 | Equal to the [stored](evidence/gate-40.png) [reference](evidence/ember-65.png) [pictures](evidence/ember-145.png) byte for byte |
| `play` with `--smoke` for `gate`, `ember`, `broken`, `bell` and `silent` | 60 pictures each, both window sizes, exit 0. Ember waited on its title at tick 0 |
| `watch` with `--smoke` for the same three recordings | 60 pictures each, exit 0, recordings unchanged |
| Five wrong requests | Exit 2 with a reason |

Repeat one of each in PowerShell from the root of a checkout, after the [Windows setup](windows.md#what-you-need).

```powershell
blood build -o rakt.exe
.\rakt.exe policy
.\rakt.exe d3d12 --json
.\rakt.exe replay fixtures/gate.rkt --verify
.\rakt.exe capture fixtures/gate.rkt 40
.\rakt.exe play gate --smoke
.\rakt.exe watch fixtures/gate.rkt --smoke
```

The smoke runs are muted and send no keys. They measure no frame rate and compare no pixels on the screen. The debug layer was not installed. The [host record](platforms.md#windows-x64--2026-12-30) lists what these checks leave out.
