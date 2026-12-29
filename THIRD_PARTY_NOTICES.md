# Inventory

Original engine, examples, tooling, tests, documentation and marks are covered by [MIT](LICENSE). No third-party sources, assets or fonts are vendored.

* All .blood files use [Blood and std 0.0.19](https://github.com/anomalyco/blood/tree/v0.0.19) by Anomaly, MIT. Keep the [license](https://github.com/anomalyco/blood/blob/v0.0.19/LICENSE) and applicable third-party and Unicode notices with redistributions. The compiler archive includes these notices.
* Apple Clang 21 and SDK 27.3 are external build tools. macOS provides libSystem at runtime under Apple’s terms. No SDK or driver is redistributed.
* The SVG letters are original paths. The tagline requests a locally installed monospace face.

The native adapter in platform/mac.blood uses Apple AppKit (including NSSound), Foundation, the Objective-C runtime and poll from libSystem, supplied by macOS. The game builds use no third-party engine, renderer, physics, interpreter or model. PNG uses the bundled Blood standard library. FFmpeg 8.1.2 was used externally to encode the documentation clip and is not shipped or linked. Actions checkout v4.2.2 is an external MIT-licensed CI step by GitHub, pinned by commit in the workflow.

Metal and QuartzCore are supplied by macOS. The original shaders in platform/probe.metal, games/ridge.metal, games/signal/signal.metal, examples/consumer/prism/prism.metal and examples/consumer/prism/opacity.metal use Metal Shading Language and are covered by the project MIT license. Device selection, resource lifetime, compilation, submission and readback checks are in Blood. The shaders include Apple's system metal_stdlib header at runtime. No driver, system headers or compiler are redistributed.

The image in docs/reference/monsoon.jpg is original AI-generated concept art for discussion. No game loads it. Last Light uses procedural shading and original Blood-synthesized audio.

The optional [Alpine Scans demo](docs/alpine-scans.md) uses [Poly Haven assets](https://polyhaven.com/license) under CC0 1.0. The repository includes the [download manifest](docs/evidence/alpine-scans-assets.json) and rendered sample images. The source textures and models are downloaded separately.

The star places, drifts and magnitudes in examples/consumer/heavencheck/reference.json are facts from [Wikidata](https://www.wikidata.org/wiki/Wikidata:Copyright), published under CC0 1.0. The directions beside them were computed with Skyfield 1.55 (MIT) and the JPL ephemeris DE440s. Neither is shipped or linked.
