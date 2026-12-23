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
| Windows, mobile, audio callback | planned | No verified consumer builds |

Planned means untried. Blocked means an observed obstacle. Compiles means a successful build. Runs means observed execution. Tested means specific checks passed. Supported requires ongoing regression coverage. Blood has profile and bench, with no standalone source formatter listed by this release.

## Headless target

On the M0 host `blood build rakt.headless --target x86_64-unknown-linux-gnu --emit ir -o out/linux-headless` produced LLVM IR without Objective-C calls. The alternate entry restricts discovery to commands that work without a window. A [native x86-64 runner](https://github.com/notakshayp/rakt/actions/runs/51355302836/job/158661156219) tested simulation, PNG, MCP and CLI parity at 1b7caf8. Linux windowing is unimplemented. The CI matrix pins the Linux x86-64 archive to SHA-256 `1ed9c1a22f26a5de04901a0cd2ac4e5dc86fc74dc1151231d30cc01f88a1b9c8`.

## Native first light · 2026-12-23

On the M0 host, direct Blood bindings reached AppKit, Foundation and the Objective-C runtime. The disposable NSRect argument probe emitted a pointer in LLVM IR for a by-value record and produced invalid frame dimensions. On arm64 the binding passes the homogeneous coordinates in four double argument registers. No C glue is linked. Do not assume that workaround is portable.

The standalone application was launched outside the repository. Manual input collected a spark, paused at tick 47, stepped to 48, pinned a bookmark, resized from 1920 × 1144 to 1276 × 782 including title bar and exited with Escape. Terminal-launched sandbox probes logged unavailable macOS services and could present without keyboard focus. The standalone app received focus. The CPU path and the visible MCP capture agreed on the exact PNG at tick 40. No GPU or real-time audio callback claims. The game uses precomputed Blood PCM with NSSound for playback. Output audibility and streaming remain unverified.

## Courtyard

The 3D path is portable CPU code. Both presentation sizes use the same camera, simulation and geometry. H toggles a 640 × 360 view in a standalone game or Watch. MCP keeps a 320 × 180 frame for reproducible pixel queries. The macOS binding adds the NSSound `setVolume:` selector through `objc_msgSend`. The bell uses mono attenuation and one fixed shelter region. It has no stereo positioning or geometric audio ray tracing. The 1280 × 720 movie uses offline replay capture with the 24 kHz mono WAV. Live speaker output was not independently recorded.

## Apple Silicon Metal readback

An ad-hoc signed local QA app reached the default device, compiled the [four shader functions](../platform/probe.metal), submitted a triangle three times, waited for completion and checked both an inside and outside pixel. [Result transcribed from the app](evidence/metal.json). The targets were shared RGBA8Unorm textures sized 64 × 64, 256 × 144 and 64 × 64. Each target was destroyed after its samples. A solid red clear fails the corner check.

The same app submitted 50,787 triangles from the courtyard at spawn. The binding uses `newBufferWithBytes:length:options:` to upload 20 bytes per vertex, then `setVertexBuffer:offset:atIndex:` to bind the stream. A Depth32Float attachment uses greater-than with a zero clear. The fragment shader writes base RGB and the surface ID into RGBA8Unorm. Blood reads back 180 rows of 320 pixels with `getBytes:bytesPerRow:fromRegion:mipmapLevel:`. It checks the nearest surface identified by depth testing, without comparing floating-point depth values.

| Spawn view | Matches out of 53,706 CPU geometry pixels | Required |
| --- | ---: | ---: |
| Surface ID | 53,695 | ≥ 99% |
| Surface ID and base RGB | 53,667 | ≥ 97% |

The pass also requires at least 30,000 reference pixels and bell ID 3 at (124, 65). Pixels with CPU ID zero are excluded. This checks one camera before weather, glow and reflections. It does not measure frame rate.

`./rakt doctor --json` reports device availability in this process. `./rakt metal --json` additionally compiles the local probe and checks GPU output. Run it at the root of a trusted checkout. A missing device or failed draw returns 1. In the restricted terminal the framework returned no device. The separately launched native app completed all draws. The game stays on the CPU in both cases. Hosted builds check compilation and packaging only. No Metal window presentation, sustained performance or Intel Mac support has been verified.

To reproduce the native check after creating `out/rakt.icns` with the [packaging steps](status.md), run the following.

```sh
mkdir -p out/MetalCheck.app/Contents/MacOS out/MetalCheck.app/Contents/Resources
cp platform/MetalCheck.plist out/MetalCheck.app/Contents/Info.plist
cp platform/probe.metal out/rakt.icns out/MetalCheck.app/Contents/Resources/
blood build rakt.mac.probe -o out/MetalCheck.app/Contents/MacOS/metalcheck
codesign --force --sign - out/MetalCheck.app
codesign --verify --strict out/MetalCheck.app
open out/MetalCheck.app
```

The [binding](../platform/metal.blood) uses Metal and the Objective-C runtime directly. On Darwin arm64 the 48-byte MTLRegion crosses the ABI indirectly. The one-pixel read uses a 4-byte buffer, a stride of 4 and a 1 × 1 × 1 region. The probe is an explicit local operation. It is absent from the MCP tools.
