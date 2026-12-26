# Linux: Vulkan, windows and sound

[Package](../examples/consumer/vulkan) · [Example](../examples/consumer/vulkancheck/main.blood) · [Check](../bench/vulkan.blood)

The `vulkan` package draws with Vulkan 1.3, shows the result in an X11 window and runs calculations on the device. A game adds it beside `rakt`. It is written in Blood and calls the system libraries directly.

![A town of 100,000 things on a software device: the street and the hill, and the window](evidence/linux-vulkan.png)

## What you need

On Ubuntu 24.04:

```sh
sudo apt-get install mesa-vulkan-drivers libvulkan-dev libx11-dev glslang-tools vulkan-validationlayers xvfb libasound2-dev
```

The device needs Vulkan 1.3 with dynamic rendering, the newer barriers and buffer addresses. `blood run vulkan.main` in an exported SDK names the one that would be used.

## Use it

1. Make a `pen` and `open` a device. Pass `window_needs()` when it should show a window.
2. Create a `stage` of the size you want. Put corners and things into a `buffer` each.
3. Call `show` with the list from [`rakt.drawlist`](draw-list.md). Colors, thing numbers and depth can be read back.
4. For a window, call `window` once, `events` every frame and `reveal` after `show`. A window that changes its size gets new pictures by itself.
5. For calculations, `compile` a shader, make a `compute` pipeline and call `run`.

Every call that can fail returns the name of the Vulkan call and its code. When `lost` is set, drop everything and open the device again. `shut` and the `drop` calls use up what they get, so the compiler refuses to use it afterwards.

Raw memory stays inside the package. A game never sees an address that it could misuse, and each write to a buffer checks the end.

## Sound

The `alsa` package plays what [`rakt.speaker`](live-sound.md) prepares.

1. `open` a device. The name `default` stands for what the desktop uses.
2. Ask `wait` or `space` when it wants more, and `pull` that many frames from the line.
3. `send` them. After a break it goes on by itself and counts it in `breaks`. When `lost` is set, `shut` it and open the device again.
4. `shut` it on every way out. The compiler refuses a device that is copied, closed twice, used after closing or forgotten.

The package asks the system through the service `Sound`. A test can put its own in place of `System`, as [the check](../examples/consumer/alsacheck/loss.blood) does to break a device on purpose.

## Check it

The **Vulkan on Linux** rows in the [shared suite](benchmarks.md) keep a software device and a graphics card apart. They run the example with the validation layer. It is skipped where the tools above are missing. In an exported SDK:

```sh
xvfb-run -a -s "-screen 0 1280x800x24" blood run vulkancheck.main --release
```

Measured on llvmpipe, a software device of Mesa 25.2:

| The town of 100,000 things | Triangles | Pixels with another thing than on the CPU | Device time |
| --- | ---: | ---: | ---: |
| Street, 320 × 180 | 654,495 | 0 of 57,600 | 88 ms |
| Street, 1280 × 720 | 729,123 | 10 of 921,600 | 92 ms |
| Hill, 320 × 180 | 746,180 | 19 of 57,600 | 80 ms |
| Hill, 1280 × 720 | 809,199 | 72 of 921,600 | 96 ms |

All these pixels lie on edges. Inside of things none differ.

| Measured | Result |
| --- | ---: |
| Reports of the validation layer | 0 |
| Pixels on the desktop that differ from the image, at three sizes | 0, 0 and 0 |
| Keys, held keys, mouse, wheel and close button | All 8 events right |
| Same picture after giving up the device and starting again | Yes |
| Wrong choices when the device selects from 100,000 things, 8 views | 0 |
| Selecting them, device and CPU | 1.3 ms and 1.6 ms |

These times say nothing about graphics hardware.

The **Sound on Linux** row runs `blood run alsacheck.main --release`. It sends two seconds of two tones through the mixer line, limiter and rate change to an ALSA device that writes a file.

| Measured | Result |
| --- | ---: |
| Frames sent and written | 95,760 and 95,760 |
| Numbers that changed on the way | 0 |
| Left tone, asked for 440 Hz | 440.2 Hz |

## Limits

- No graphics hardware was tried. Frame percentiles and memory on a named Linux GPU are open.
- A lost device was not caused, only the way back from it was tried.
- Wayland works only through its X11 layer.
- Sound was sent to a file device, which takes everything at once. No real sound card, delay or break was tried.
- Shaders are compiled with `glslangValidator` when the program starts.
- Each frame waits for the device. A game needs several frames in flight.
- The renderer draws flat colors. Lights, textures and the rest of the picture are not ported.
