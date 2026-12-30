# Rakt Engine 0.0.1-prealpha.3

[Source revision c5fb12f](https://github.com/notakshayp/rakt/tree/c5fb12f6d2902a44bd9cbf19386003a17e396554) · [Demos](https://rakt-engine.notakshayp554218.chatgpt.site/#demos) · [Development report](https://rakt-engine.notakshayp554218.chatgpt.site/progress/)

The SDK includes the engine in `examples/consumer/kit`, the Vulkan 1.3 adapter in `examples/consumer/vulkan`, the Metal adapter and shader sources, the Buoy starter and the standalone examples. The Linux bundle also includes a compiled CPU sample. Rakt is experimental. See SECURITY.md.

## Try the Linux build

In the Linux x86-64 archive, open a terminal in the extracted folder. Use a writable directory on a recent glibc system such as Ubuntu 24.04.

```sh
(cd buoy && ./buoy right)
(cd buoy && ./buoy left)
```

Buoy runs in the terminal without a compiler or display. Look for 2,048 covered pixels and 70,000 audio frames in the JSON. The final state is 3 on the right and 1 on the left. This exercises CPU rendering, input, audio decoding, replay and storage.

## Use the SDK

Install [Blood 0.0.19 and its standard library](https://github.com/anomalyco/blood/releases/tag/v0.0.19) for your system. Keep the workspace together and run these commands from the extracted folder.

```sh
cd examples/consumer
blood check
blood test
```

## Run the Vulkan examples on Linux

Install the [Linux prerequisites](https://github.com/notakshayp/rakt/blob/c5fb12f6d2902a44bd9cbf19386003a17e396554/docs/linux-vulkan.md). The following commands use the same consumer directory. Set up a Vulkan 1.3 device and validation layers first. The X11 example can run on a virtual display.

```sh
blood run shadecheck.main --release -- fog-cells
blood run shadecheck.main --release -- fog-origin
blood run shadecheck.main --release -- fog-cells-cleanup
blood run shadecheck.main --release -- fog-still-cleanup
blood run shadecheck.main --release -- mirror-history
blood run shadecheck.main --release -- contact-budget
xvfb-run -a -s "-screen 0 1280x800x24" blood run vulkancheck.main --release
```

The fog comparison runs at 0 and ±16,777,216 metres. The cleanup checks deliberately trigger failures. A successful check reports both refusals and no validation errors. The device field identifies the implementation. A true software flag means the CPU ran Vulkan. These checks establish correctness on the tested device. They make no claim about hardware frame rate.

## Build a standalone project

From the same consumer directory, compile the example generator. Choose a fresh destination for each new project.

```sh
blood build yard.scaffold -o buoy-maker
./buoy-maker north "$(cat ../../REVISION)" console
./buoy-maker north "$(cat ../../REVISION)" verify
(cd north/release && ./buoy right)
```

[Standalone guide](https://github.com/notakshayp/rakt/blob/c5fb12f6d2902a44bd9cbf19386003a17e396554/docs/standalone.md) · [Metal guide](https://github.com/notakshayp/rakt/blob/c5fb12f6d2902a44bd9cbf19386003a17e396554/docs/metal-consumer.md)

Rakt uses the MIT license. See LICENSE, THIRD_PARTY_NOTICES.md, the Unicode license beside the word fixtures, and the Blood notices in `notices/`. The compiler, operating system SDKs and drivers are separate downloads.

## New in this build

From `examples/consumer`, run `blood run shinecheck.main --release` to compare reflections across five surface roughness levels or `blood run tubecheck.main --release` to check fluorescent lighting. Both demos use the CPU.

For 400% menus use `blood run prism.menu_zoom --release -- --captures`. To check audio recovery use `blood run prism.speaker_rate --release -- starter/ember.wav`. A successful retry matches 237 frames of clean PCM. The narrow menu check verifies focus, activation and all eight English Settings glyphs at widths of 200, 320 and 640 pixels.

Use `blood run prism.menu_settings --release -- --captures` to compare text scales across four languages. The Settings status should show 100%, 200% and 400% in each language.
