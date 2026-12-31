# Windows: Direct3D 12, input and sound

[Player guide](../games/signal/windows/README.md) · [Release builder](../bench/windows_release.blood) · [Checks](../bench/windows.blood) · [Coast scene](windows-scene.md)

[Last Light](last-light.md) builds and runs as a native Windows x64 game. It uses Direct3D 12, Win32 and WinMM through Blood bindings, without C or C++ code. The other games have no Windows window yet.

## What you need

**To play:** Windows 10 or 11 x64, a processor with AVX2, a Direct3D 12 adapter with Shader Model 5.1 and the [Microsoft Visual C++ x64 runtime](https://learn.microsoft.com/cpp/windows/latest-supported-vc-redist).

**To build,** also install:

- Git for Windows.
- LLVM with `clang.exe` 16 or newer and `lld-link.exe`. The recorded build used [LLVM 21.1.8](https://github.com/llvm/llvm-project/releases/tag/llvmorg-21.1.8). SHA-256 of `LLVM-21.1.8-win64.exe`: `7a5386c26497db1691f320121e5b113364dd0274b98e55f15f4dbc00c0450113`.
- Visual Studio Build Tools with the C++ desktop workload and a Windows 10 or 11 SDK.
- Blood 0.0.19, built as below.
- For the first build of Blood, a Linux x86-64 machine or WSL2 with Clang 16 or newer. A Mac works too.

Run every Windows command below in PowerShell, started from the **x64 Native Tools Command Prompt** of Visual Studio with `powershell`. Avoid Git Bash. It can put its own `tar` first, which cannot write the ZIP.

**Keep the paths short.** With the default Windows path limit, fresh Blood builds became unreliable once a package folder reached 95 characters and always failed from 98, with `rejected emit: I/O errno 2`. Benchmarks and releases build several folders down, so clone to a path of at most 50 characters, such as `C:\src\rakt`.

## Build Blood 0.0.19

The [0.0.19 release](https://github.com/anomalyco/blood/releases/tag/v0.0.19) has no Windows archive. Blood describes its Windows support as experimental. These steps follow `docs/windows-bootstrap.md` in its source.

1. On Linux, WSL2 or a Mac, install the released compiler and compare the archive with the SHA-256 in the [host record](platforms.md). Then write the compiler as LLVM IR. The folder takes about 1 GB.

   ```sh
   git clone --branch v0.0.19 --depth 1 https://github.com/anomalyco/blood.git
   cd blood
   git rev-parse HEAD   # 2d107f137191b2c89b36998034017627a48fbf34
   blood load .
   blood build blood.drive.main --emit ir --target x86_64-pc-windows-msvc -o ir-win
   ```

2. On Windows, clone the same tag with LF line endings and without symlinks.

   ```powershell
   git clone -c core.autocrlf=false -c core.eol=lf -c core.symlinks=false --branch v0.0.19 --depth 1 https://github.com/anomalyco/blood.git C:\src\blood
   cd C:\src\blood
   ```

3. Copy `ir-win` into `C:\src\blood`. Build a first compiler from it, then the real one and its standard library.

   ```powershell
   powershell -ExecutionPolicy Bypass -File ir-win\bootstrap.ps1
   $seed = (Resolve-Path .\ir-win\blood0.exe).Path
   & $seed load .
   & $seed build blood.drive.main -o .\blood.exe
   .\blood.exe build --std-store .\std-store
   ```

4. Put it on `PATH`. Repeat this step in each new window.

   ```powershell
   $env:BLOOD_STD_STORE = 'C:\src\blood\std-store'
   $env:PATH = 'C:\src\blood;' + $env:PATH
   blood --version
   ```

Expect `blood 0.0.19` with store vintage `#c0ae8ad1`. The first hash identifies the compiler build and can differ.

## Build and play Last Light

```powershell
git clone https://github.com/notakshayp/rakt.git C:\src\rakt
cd C:\src\rakt
blood check
blood test
blood run rakt.windows
if ($LASTEXITCODE -ne 0) { throw 'The Windows build failed.' }
$release = Get-Content out\windows\latest.json -Raw | ConvertFrom-Json
& $release.player
```

`rakt.windows` builds the **working tree**, including uncommitted edits. Each run uses a new folder under `out/windows` and prints the paths of the player, the ZIP and the receipt.

### Controls

| Action | Keyboard or mouse | XInput controller |
| --- | --- | --- |
| Forward, reverse | W, S | Left stick or D-pad |
| Turn | A, D | Left stick or D-pad |
| Look | Arrows, or drag with the left button | Right stick |
| Center the view | C | B |
| Rescue, within 6 m | Space | A |
| Sunset or night | N | Y |
| Start again | R | Back |
| Quit | Esc or the close button | |

The title bar shows the distance. Losing focus, minimizing or opening a window menu pauses the boat and the sound and releases every held control. Without a sound device the game stays silent. If the graphics device is lost during play, the game opens a new one once and continues from the same tick.

### Options

| Option | Effect |
| --- | --- |
| `--demo` | Muted automatic rescue, 480 frames |
| `--route` | Print the six checkpoints of the fixed course without a window or device |
| `--capture DIR` | Write six 1280 × 720 pictures, `signal-route.json` and `report.json` |
| `--bench DIR` | Time 192 frames each at sunset and night, off screen. Write the samples and `report.json` |
| `--smoke` | Muted window check that resizes, minimizes and restores |
| `--adapter N` | Use DXGI adapter `N` |
| `--validate` | Ask for the Direct3D 12 debug layer. `"validation":false` means that it is not installed |

Choose at most one of the first five. `--route` takes no other option. The program returns 0 on success, 1 on failure, 2 for wrong arguments and 3 when it cannot print. It is a console program, so start it from PowerShell to read an error.

## Check the rescue

```powershell
& $release.player --demo
& $release.player --capture out\signal
Get-Content out\signal\signal-route.json
```

Let the muted `--demo` finish. Its report must show `"ticks":480`, `"rescue_tick":390`, `"frames":480` and `"presented":480`. Run it again and press **Esc** or close the window early. It exits with code 1 and reports `demo cancelled` with the counts so far. A run that draws all 480 frames but misses a presentation also exits with code 1 and reports `incomplete demo presentation`. In ordinary play you can quit at any time.

Look for the red light to turn green on tick 390. The [route](evidence/signal-route.json) records six checkpoints over 480 simulation ticks at 60 Hz. The [eight-second clip](evidence/windows-signal.mp4) shows the automatic pilot on a Radeon RX 9060 XT. The recording captured every second tick off screen at 1280 × 720 and encoded the 240 frames at 960 × 540, 30 fps, without sound. Its raw rescue frame matched the player's sunset capture byte for byte. Use the benchmark for timings.

![The green buoy at tick 390. Metal on the left and Direct3D 12 on the right, with sunset above night.](evidence/windows-pair.png)

The left column shows the repository's [Metal references](last-light.md#one-course-two-skies). The right shows the Windows player. Both columns are half size. The [image checks](../bench/windows_images.blood) use the six full-size images, including the red buoy without a rescue and a view of the shore. For each RGB channel, mean absolute error must stay at or below 3 codes overall and 12 per 40 × 40 tile. At most 2% of all pixels and 25% of any tile may differ by more than 24 codes in any channel. Each view must be distinct, and both buoy states must match their own lamp reference more closely than the other.

## What ships

`LastLight-win-x64.zip` holds one folder with exactly these files:

| File | Purpose |
| --- | --- |
| `LastLight.exe` | The game |
| `signal-vs.dxbc`, `signal-ps.dxbc` | Shaders compiled from [signal.hlsl](../games/signal/signal.hlsl) |
| `shaders.json` | Size and BLAKE3 hash of both shaders |
| `README.md`, `LICENSE`, `THIRD_PARTY_NOTICES.md` | Player guide and notices |

The game reads the shaders beside its executable and refuses to start when either differs from `shaders.json`. It contains no shader compiler. `release.json` stays in the build folder and records the size and hash of every file.

The build is **unsigned** and has no installer. The Visual C++ runtime is not included.

If you invoke `cook.exe` directly, use a new destination and wait for exit code 0 before reading it. The cooker refuses to overwrite existing output. An interrupted run can leave a sibling folder ending in `.cooking`. Inspect it before retrying or use a fresh name.

## Packages for your own game

| Package | Purpose |
| --- | --- |
| [d3d12](../examples/consumer/d3d12) | Devices, images, buffers, pipelines, compute, indirect draws, windows and recovery |
| [winhost](../examples/consumer/winhost) | Win32 window, keyboard, mouse, DPI and XInput |
| [waveout](../examples/consumer/waveout) | PCM output through WinMM `waveOut` |
| [dxcook](../examples/consumer/dxcook) | Compile HLSL to DXBC while packaging |
| [headland](windows-scene.md) | CPU reference scene and compute workloads |
| [wincheck](../examples/consumer/wincheck) | Compare D3D12 results with that reference |

They are members of the [Windows workspace](../examples/winrelease/workspace.blood), not of the shared consumer workspace. `rakt.windows` stages all of them beside the SDK.

## Check it

Commit first. The suite tests the committed `HEAD`, not your edits.

```powershell
blood run rakt.bench                 # portable checks, no window
blood run rakt.bench -- --windows    # adds the release and hardware checks
```

The second command opens windows and takes the focus. Leave the desktop alone, run nothing else on the graphics card and do one hardware run at a time. Sound checks send silence. The [benchmark guide](benchmarks.md#windows-desktop) explains how to read the reports.

To check one part, build it in the folder that `rakt.windows` printed:

```powershell
cd (Split-Path $release.receipt)
blood build d3d12.main --release -o d3d12.exe
.\d3d12.exe --list
.\d3d12.exe --adapter 0
blood build wincheck.main --release -o wincheck.exe
.\wincheck.exe cooked\checks evidence\scene --adapter 0
```

`d3d12.exe` ends with `PASS` when every byte matches. `wincheck.exe` prints a JSON report and saves its pictures in `evidence\scene`.

For your own Windows program, put [`provide { d3d12.Real }`](../examples/consumer/d3d12/abi.blood) around all device work once at startup. Make the validation decision on the first [`open`](../examples/consumer/d3d12/device.blood). If you need the debug layer, set `validate:true` there. The same provider enables the layer at most once, remembers when it is unavailable, and rejects late activation with `DXGI_ERROR_INVALID_CALL`. A second provider has its own state. Never nest or replace the provider or create devices outside it. [Enabling the layer after device creation](https://learn.microsoft.com/windows/win32/api/d3d12sdklayers/nf-d3d12sdklayers-id3d12debug-enabledebuglayer) removes the existing device.

Drop the window, buffers and images, then call [`d3d12.shut_strict(move d)`](../examples/consumer/d3d12/strict.blood). Require no `fault` and `left == .Some(0)`. Inspect `d3d12.said(end.heard)` for messages and `d3d12.doubt(end.heard)` for a failure to read the log. `.Absent` means there was no validation. A device that timed out may still use its objects, so its reference count is unknown.

Last Light retries once when device loss interrupts live play. A loss discovered only at shutdown fails the run without opening another window. A successful restart preserves any diagnostic failure from the first device.

## Hear the rescue

Play [the Windows rescue call](evidence/windows-rescue.wav). The sea is audible first. At **1.00 s** the radio sounds twice, followed by its echo. To try it in the shipped player, run `& $release.player` without options, steer with WASD and press Space within six metres. Keep the window in front for two seconds after the light turns green.

The clip comes from ordinary play on Windows 11 at `2bbb1fd`. A test build used a Blood layer around [the WinMM output](../examples/consumer/waveout) to copy the game's own PCM on successful `waveOutWrite` calls. It recorded no microphone or desktop audio. The player presented 456 frames and confirmed the rescue at tick 343. The device returned all 182,880 stereo frames without a reset, rejected write or shortage. All 365,760 sample values matched [the sea and radio mix](../games/signal/windows/sea.blood), including the full 28,800-frame call in 120 blocks.

The WAV contains 2.7 seconds of those samples unchanged, at 24 kHz and 16 bits per channel. This checks what WinMM accepted and finished. Speaker volume and sound quality depend on the listening setup. The release has no capture layer.

## What works elsewhere only

The root command builds on Windows without its desktop part:

```powershell
cd C:\src\rakt
blood build rakt.headless -o rakt.exe
.\rakt.exe policy
.\rakt.exe scenario run signal --json
```

Replays, captures, audio export and `mcp --project .` work in it. Keep any other executable under `out`, or `policy` refuses it.

These need macOS:

- `blood build -o rakt`, which builds `rakt.main` with AppKit and Metal.
- `rakt play`, `rakt watch`, `rakt metal` and `rakt mcp --project ROOT --visible`.
- `rakt.bench` with `--metal`, `--desktop`, `--depot`, `--sustain` or `--sustain-desktop`. Windows refuses these options.
- The app bundles in the [verification journal](status.md) and [Last Light](last-light.md#reproduce).

## Limits

- Hardware runs so far used one Windows 11 PC with two AMD adapters. NVIDIA, Intel and Windows 10 are untested.
- The debug layer was not installed there, so Windows validated no Direct3D 12 call. Install the optional Windows feature **Graphics Tools** to include it. The suite reports it as skipped otherwise.
- No controller was connected. The suite always skips the sticks and buttons, which need a person.
- The shared benchmark uses silent audio. The [rescue call](#hear-the-rescue) comes from a separate play session.
- The device-loss check removes the device of its own process. A driver reset or an unplugged card was not tried.
- Pictures are compared with the Metal references within [fixed tolerances](../bench/windows_images.blood). They are not identical.
- `--bench` waits for the GPU after each frame and presents nothing. It does not measure the frame rate on screen.
- No Windows job runs in CI. Windows on ARM64 was not tried.
