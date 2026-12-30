# Inventory

Original engine, examples, tooling, tests, documentation and marks are covered by [MIT](LICENSE). No third-party sources, assets or fonts are vendored.

* All .blood files use [Blood and std 0.0.19](https://github.com/anomalyco/blood/tree/v0.0.19) by Anomaly, MIT. Keep the [license](https://github.com/anomalyco/blood/blob/v0.0.19/LICENSE) and applicable third-party and Unicode notices with redistributions. The compiler archive includes these notices.
* Apple Clang 21 and SDK 27.3 are external build tools. macOS provides libSystem at runtime under Apple’s terms. No SDK or driver is redistributed.
* The SVG letters are original paths. The tagline requests a locally installed monospace face.

The native adapter in platform/mac.blood uses Apple AppKit (including NSSound), Foundation, the Objective-C runtime and poll from libSystem, supplied by macOS. The game builds use no third-party engine, renderer, physics, interpreter or model. PNG uses the bundled Blood standard library. FFmpeg 8.1.2 was used externally to encode the documentation clip and is not shipped or linked. GitHub Actions checkout v4.2.2 and [cache v6.1.0](https://github.com/actions/cache/blob/55cc8345863c7cc4c66a329aec7e433d2d1c52a9/LICENSE) are external MIT-licensed CI steps pinned by commit.

Metal and QuartzCore are supplied by macOS. The original shaders in platform/probe.metal, games/ridge.metal, games/signal/signal.metal, examples/consumer/prism/prism.metal and examples/consumer/prism/opacity.metal use Metal Shading Language and are covered by the project MIT license. Device selection, resource lifetime, compilation, submission and readback checks are in Blood. The shaders include Apple's system metal_stdlib header at runtime. No driver, system headers or compiler are redistributed.

The star places, drifts and magnitudes in examples/consumer/heavencheck/reference.json are facts from [Wikidata](https://www.wikidata.org/wiki/Wikidata:Copyright), published under CC0 1.0. The directions beside them were computed with Skyfield 1.55 (MIT) and the JPL ephemeris DE440s. Neither is shipped or linked.

The image in docs/reference/monsoon.jpg is original AI-generated concept art for discussion. No game loads it. Last Light uses procedural shading and original Blood-synthesized audio.

The optional [Alpine Scans demo](docs/alpine-scans.md) uses [Poly Haven assets](https://polyhaven.com/license) under CC0 1.0. The repository includes the [download manifest](docs/evidence/alpine-scans-assets.json) and rendered sample images. The source textures and models are downloaded separately.

## Windows

The Windows packages call system libraries directly: d3d12, dxgi, user32, gdi32, imm32, winmm, xinput and kernel32. The Blood runtime also uses ws2_32, bcrypt and the Universal C Runtime. Windows supplies all of them under Microsoft's terms.

LastLight.exe, the root command and the CPU game programs need the Microsoft Visual C++ x64 runtime. It is installed separately and is not part of the Last Light archive. The Windows SDK, the Visual C++ build tools and LLVM are external build tools.

The packaging step and the root command compile shaders with d3dcompiler_47 from Windows. LastLight.exe neither ships nor loads that compiler. The shaders in games/signal/signal.hlsl and examples/windows/headland/shaders.blood are original and covered by the project MIT license, as are the compiled signal-vs.dxbc and signal-ps.dxbc.

## Unicode CLDR

The plural rules in engine/words.blood and the reference forms in examples/consumer/wordcheck/reference.json are derived from the cardinal plural rules of [Unicode CLDR 49.1.0](https://github.com/unicode-org/cldr-json/tree/49.1.0), taken from the cldr-core package. The rules and forms come under the Unicode License V3. Its full text is at the end of [engine/words.blood](engine/words.blood) and [beside the reference](examples/consumer/wordcheck/UNICODE-LICENSE.md), so it goes along with an exported SDK or example. Keep it with copies of either file. The example sentences are original.
