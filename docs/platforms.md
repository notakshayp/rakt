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
| Linux, Windows, mobile, Metal, audio device, packaging | planned | No verified consumer builds |

Planned means untried. Blocked means an observed obstacle. Compiles means a successful build. Runs means observed execution. Tested means specific checks passed. Supported requires ongoing regression coverage. Blood has profile and bench, with no standalone source formatter listed by this release.
