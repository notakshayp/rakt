# Inventory

Original engine, examples, tooling, tests, documentation and marks are covered by [MIT](LICENSE). No third-party sources, assets or fonts are vendored.

* All .blood files use [Blood and std 0.0.19](https://github.com/anomalyco/blood/tree/v0.0.19) by Anomaly, MIT. Keep the [license](https://github.com/anomalyco/blood/blob/v0.0.19/LICENSE) and applicable third-party and Unicode notices with redistributions. The compiler archive includes these notices.
* Apple Clang 21 and SDK 27.3 are external build tools. macOS provides libSystem at runtime under Apple’s terms. No SDK or driver is redistributed.
* The SVG letters are original paths. The tagline requests a locally installed monospace face.

The native adapter in platform/mac.blood uses Apple AppKit (including NSSound), Foundation, the Objective-C runtime and poll from libSystem, supplied by macOS. The game builds use no third-party engine, renderer, physics, interpreter or model. PNG uses the bundled Blood standard library. FFmpeg 8.1.2 was used externally to encode the documentation clip and is not shipped or linked. Actions checkout v4.2.2 is an external MIT-licensed CI step by GitHub, pinned by commit in the workflow.

Metal and QuartzCore are supplied by macOS. The original shaders in platform/probe.metal, games/ridge.metal, games/signal/signal.metal, examples/consumer/prism/prism.metal and examples/consumer/prism/opacity.metal use Metal Shading Language and are covered by the project MIT license. Device selection, resource lifetime, compilation, submission and readback checks are in Blood. The shaders include Apple's system metal_stdlib header at runtime. No driver, system headers or compiler are redistributed.

The image in docs/reference/monsoon.jpg is original AI-generated concept art for discussion. No game loads it. Last Light uses procedural shading and original Blood-synthesized audio.

The optional [Alpine Scans demo](docs/alpine-scans.md) uses [Poly Haven assets](https://polyhaven.com/license) under CC0 1.0. The repository includes the [download manifest](docs/evidence/alpine-scans-assets.json) and rendered sample images. The source textures and models are downloaded separately.

## Unicode CLDR

The plural rules in engine/words.blood and the reference forms in examples/consumer/wordcheck/reference.json are derived from the cardinal plural rules of [Unicode CLDR 49.1.0](https://github.com/unicode-org/cldr-json/tree/49.1.0), taken from the cldr-core package. The sentences there are original. Keep this notice with copies of either file.

```text
UNICODE LICENSE V3

COPYRIGHT AND PERMISSION NOTICE

Copyright © 2001–2026 Unicode, Inc.

NOTICE TO USER: Carefully read the following legal agreement. BY
DOWNLOADING, INSTALLING, COPYING OR OTHERWISE USING DATA FILES, AND/OR
SOFTWARE, YOU UNEQUIVOCALLY ACCEPT, AND AGREE TO BE BOUND BY, ALL OF THE
TERMS AND CONDITIONS OF THIS AGREEMENT. IF YOU DO NOT AGREE, DO NOT
DOWNLOAD, INSTALL, COPY, DISTRIBUTE OR USE THE DATA FILES OR SOFTWARE.

Permission is hereby granted, free of charge, to any person obtaining a
copy of data files and any associated documentation (the "Data Files") or
software and any associated documentation (the "Software") to deal in the
Data Files or Software without restriction, including without limitation
the rights to use, copy, modify, merge, publish, distribute, and/or sell
copies of the Data Files or Software, and to permit persons to whom the
Data Files or Software are furnished to do so, provided that either (a)
this copyright and permission notice appear with all copies of the Data
Files or Software, or (b) this copyright and permission notice appear in
associated Documentation.

THE DATA FILES AND SOFTWARE ARE PROVIDED "AS IS", WITHOUT WARRANTY OF ANY
KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF
MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT OF
THIRD PARTY RIGHTS.

IN NO EVENT SHALL THE COPYRIGHT HOLDER OR HOLDERS INCLUDED IN THIS NOTICE
BE LIABLE FOR ANY CLAIM, OR ANY SPECIAL INDIRECT OR CONSEQUENTIAL DAMAGES,
OR ANY DAMAGES WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS,
WHETHER IN AN ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION,
ARISING OUT OF OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THE DATA
FILES OR SOFTWARE.

Except as contained in this notice, the name of a copyright holder shall
not be used in advertising or otherwise to promote the sale, use or other
dealings in these Data Files or Software without prior written
authorization of the copyright holder.

SPDX-License-Identifier: Unicode-3.0
```
