# Windows: Direct3D 12, input and sound

[Player guide](../games/signal/windows/README.md) · [Release builder](../bench/windows_release.blood) · [Checks](../bench/windows.blood) · [Coast scene](windows-scene.md)

Rakt runs natively on Windows x64. Blood bindings provide windows, input, sound and Direct3D 12. Build Blood once to run the examples below.

| Goal | Start here |
| --- | --- |
| Play from a checkout | [`rakt play`](#the-root-command) opens Last Light on Direct3D 12. [`rakt play NAME`](#play-the-cpu-games) opens the CPU games |
| Step through a recording | [`rakt watch`](#replay-and-capture) |
| Follow an agent and take over | [`rakt mcp --visible`](#let-an-agent-play-in-a-window) |
| Build the CPU games or a viewer as programs | [`arcade`, `lookout_game` and `viewer`](#build-the-cpu-games-as-programs) |
| Package Last Light for another PC | [`blood run rakt.run.windows.main`](#build-and-play-last-light) |

## What you need

The players require Windows 10 or 11 x64, a processor with AVX2 and the [Microsoft Visual C++ x64 runtime](https://learn.microsoft.com/cpp/windows/latest-supported-vc-redist). Last Light and the `d3d12` check also need a Direct3D 12 adapter with Shader Model 5.1. The [host record](platforms.md#windows-x64--2026-12-30) covers Windows 11.

Building from source also requires these tools.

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

4. Put it on `PATH`. Repeat this step in each new window before you build.

   ```powershell
   $env:BLOOD_STD_STORE = 'C:\src\blood\std-store'
   $env:PATH = 'C:\src\blood;' + $env:PATH
   blood --version
   ```

Expect `blood 0.0.19` with store vintage `#c0ae8ad1`. The first hash identifies the compiler build and can differ.

## The root command

```powershell
git clone https://github.com/notakshayp/rakt.git C:\src\rakt
cd C:\src\rakt
blood check
blood test
blood build -o rakt.exe
.\rakt.exe doctor --json
.\rakt.exe d3d12 --json
.\rakt.exe play
```

`doctor` should report `"gpu":"d3d12_device_available"`. `d3d12` should print `"ok":true`. `play` then opens Last Light with the [controls below](#controls).

Start `rakt.exe` from the root of the checkout. It reads the shader, the scenarios and the recordings there and writes to `out`.

| Command | What it does |
| --- | --- |
| `doctor --json` | Reports `d3d12_device_available`, `d3d12_software_only` or `no_d3d12_device` without opening a window |
| `d3d12 --json` | Compiles a small shader, draws a triangle three times off screen and reads it back. The counterpart of `metal --json` |
| `play [signal]` | Compiles [signal.hlsl](../games/signal/signal.hlsl) from the checkout and plays Last Light. Takes no options |
| `play NAME` | Opens `ember`, `gate`, `broken`, `bell` or `silent`, drawn by the CPU |
| `watch [FILE]` | Verifies a recording and opens it paused. The default is `fixtures/ember.rkt` |
| `mcp --project ROOT --visible` | Serves an agent over standard input and output and shows its game in a window |

`play NAME` and `watch` accept `--cpu`, which changes nothing here because the CPU always draws them. With `--smoke` they run without sound, present 60 pictures, resize the window twice and end by themselves.

These windows return 0 on success, 2 for wrong arguments, 3 when a capture cannot be written and 4 when the window fails. `watch` returns 1 for a recording that does not verify. `d3d12` and Last Light report a failure as JSON with `"ok":false` and return 1.

Replays, captures, audio export and `mcp --project .` work without a window, as on Linux. `blood build rakt.run.headless.main -o out\rakt-headless.exe` builds only those commands and leaves out Direct3D, the window and sound. Keep every executable except `rakt.exe` under `out`, or `policy` refuses it.

The root has a [workspace](../workspace.blood) because `rakt.main` uses four of the [packages below](#packages-for-your-own-game). `blood check` and `blood test` cover all of them, on every system.

## Play the CPU games

```powershell
.\rakt.exe play ember
.\rakt.exe play bell
```

| Name | What to do |
| --- | --- |
| `ember` | Press **Space**, then collect five lights before the rain wins |
| `gate` | Walk right onto the plate. The gate opens |
| `broken` | The same yard with a gate that stays shut, for debugging |
| `bell` | The Fourth Bell. Walk to the bell, ring it and enter the shelter |
| `silent` | The same courtyard with a gate that does not hear the bell |

| Key | Action |
| --- | --- |
| **WASD** or arrows | Move. In the courtyard W and S walk, A and D turn |
| **Space** | Start Ember or ring the bell |
| **P** · **N** | Pause or resume · advance one tick and pause |
| **R** | Start again |
| **B** | Pin a note to this moment. **Enter** keeps it, **Esc** cancels |
| **C** | Save the recording so far and a picture |
| **H** | In the courtyard, switch between 320 × 180 and 640 × 360 |
| **F** | In the courtyard, take a still through the lens. Press **F** again to return |
| **Esc** or **Q** | Quit |

These games use the keyboard only. Switching to another window, minimizing or holding the title bar pauses the game and releases every key. Press **P** to go on. A run ends after 3,600 ticks, one minute of play.

## Replay and capture

```powershell
.\rakt.exe watch fixtures/ember.rkt
```

Press **Space** or **P** to play, **Left** and **Right** to move one tick and **R** to return to the start. **T** takes over at the current tick. Then **P** starts your own branch. The recording that you opened stays unchanged.

To reproduce the [Ember reference](evidence/watch-44.png), step right to tick 45. Press **B**, type `WHY UP` and press **Enter**. Step left once. The note stays at tick 45 and the replay reads **PAUSED 44**. At 960 × 540, every pixel of the Windows client area below matched the reference enlarged three times with nearest-neighbor sampling.

![Ember in the Windows replay viewer at tick 44 with a note from tick 45](evidence/windows-watch-44.png)

**C** saves the inputs through the current tick in `out/live.rkt` and the picture without the status strip in `out/live.png`. It needs at least one tick. If you are watching one of those two files, the pair goes to a new folder such as `out/watch-0` instead. Use these commands to verify and reopen a capture.

```powershell
.\rakt.exe replay out/live.rkt --verify
.\rakt.exe watch out/live.rkt
```

Rakt writes both files in a temporary folder beside the capture. It keeps an empty `out/.capture.lock` so two windows cannot replace the pair at once. A busy lock or a folder in place of either file ends the save with exit code 3. If the recording cannot be replaced, Rakt puts the old picture back. If that also fails, look for the `.capture-N.png` file that the message names. A crash or power loss can interrupt the swap.

You can also export recordings without opening a window.

```powershell
.\rakt.exe replay fixtures/ember.rkt --verify
.\rakt.exe capture fixtures/ember.rkt 65
.\rakt.exe audio fixtures/ember.rkt
(Get-FileHash out/ember-65.png).Hash -eq (Get-FileHash docs/evidence/ember-65.png).Hash
```

Expect `"verified_ticks":145` and, at the end, `True`. The sound is in `out/ember.wav`.

## Let an agent play in a window

Give your MCP client the full path of the executable and of the checkout. Leave out `--visible` for the same server without a window.

Some clients hide the console when they start the server. With `--visible`, Rakt still shows the game window. If you start it minimized, it stays minimized until you restore it. You can minimize it again while the agent plays.

```json
{"mcpServers":{"rakt":{"command":"C:\\src\\rakt\\rakt.exe","args":["mcp","--project","C:\\src\\rakt","--visible"]}}}
```

The window waits for `session_start`. The agent then plays any of the five CPU games. **T** takes control from the agent and pauses, **P** resumes, **N** advances one tick and **T** gives control back. **B** also takes control and pins a note that the agent can read and answer. [Agent controls](agent.md#watch-the-mcp-session) has the tools and the rules for both sides.

To try it without a client, send the seven recorded requests and the initialization notification. PowerShell has no `<`, so `cmd` redirects the files.

```powershell
New-Item -ItemType Directory -Force out | Out-Null
cmd /c '.\rakt.exe mcp --project . --visible < fixtures\visible.jsonl > out\replies.jsonl'
$last = Get-Content out\replies.jsonl | Select-Object -Last 1 | ConvertFrom-Json
[IO.File]::WriteAllBytes("$PWD\out\mcp.png", [Convert]::FromBase64String($last.result.content[0].data))
(Get-FileHash out\mcp.png).Hash -eq (Get-FileHash docs\evidence\gate-40.png).Hash
```

The last reply shows the open gate at tick 40, so the comparison should print `True`.

- Give each session its own input and output. Use pipes or files. Only one process should read the input. Do not change a pipe's mode or write to the server's output while it runs.
- The server needs permission to read and change the output pipe's mode. A socket or a pipe that refuses the initial mode check gives exit code 4 before a window opens.
- Send one UTF-8 request per line. At most 65,536 bytes may precede LF, including any CR.
- Read replies while you send requests. The server finishes each reply before reading again. Closing input ends the session once all replies have gone out. A full output pipe can keep the window open until you read or close it.
- Closing the window, **Esc** and **Q** end the session too. The server stops trying to send the last reply after 250 ms without progress or two seconds in total. An unfinished reply may be cut short. Windows still has to complete any outstanding I/O cancellation.
- Losing the focus does not pause a game that the agent controls. While you drag the window or hold its menu open, replies wait.

## Build the CPU games as programs

Three entries build a single game or a viewer without the commands above. Keep them under `out`.

```powershell
New-Item -ItemType Directory -Force out\players | Out-Null
blood build rakt.run.arcade.main -o out\players\arcade.exe
blood build rakt.run.lookout_game.main -o out\players\lookout_game.exe
blood build rakt.run.viewer.main -o out\players\viewer.exe
Copy-Item fixtures\ember.rkt out\players\demo.rkt
.\out\players\viewer.exe
```

| Program | Contents | Files it needs |
| --- | --- | --- |
| `arcade.exe` | Ember | None |
| `lookout_game.exe` | The Fourth Bell | None |
| `viewer.exe` | One recording, opened paused | `demo.rkt` in the same folder |

They start from any folder and never write captures, so **C** does nothing. They contain no Direct3D, shader compiler or agent server. `viewer.exe` accepts any recording under the name `demo.rkt`. It ends without a message, with 2 when the file is missing or malformed and with 1 when it does not verify. On another PC all three need the Visual C++ runtime named above. They are unsigned.

## Build and play Last Light

`rakt play` needs the checkout. This builds the separate player, `LastLight.exe`, which runs without it. Clone the repository first, as [above](#the-root-command).

```powershell
cd C:\src\rakt
blood run rakt.run.windows.main
if ($LASTEXITCODE -ne 0) { throw 'The Windows build failed.' }
$release = Get-Content out\windows\latest.json -Raw | ConvertFrom-Json
& $release.player
```

`rakt.windows` builds the **working tree**, including uncommitted edits. Each run uses a new folder under `out/windows` and prints the paths of the player, the ZIP and the receipt.

### Controls

`rakt play` and `LastLight.exe` run [the same game code](../games/signal/desktop) and share these controls.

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

These belong to `LastLight.exe`. `rakt play signal` takes none.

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

`LastLight-win-x64.zip` contains one folder with the files listed below.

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

They are members of the [Windows workspace](../examples/winrelease/workspace.blood), not of the shared consumer workspace. The first four are also members of the [root workspace](../workspace.blood). `rakt.windows` stages all of them beside the SDK.

### Mouse clicks in menus

When Windows takes mouse capture away, `winhost.pump` releases held buttons so a drag can end. For a menu that acts on release, check `winhost.mouse_cancelled(w, 1)` after each pump. If true, cancel the pending left click and ignore left button events from that pump. A release can arrive while the window still has focus and the pointer is still over **Quit**.

The flag covers the whole pump and clears at the start of the next one. Buttons 1 through 5 use the same numbers as `Event.Button`. A normal button up followed by the end of capture leaves the flag clear for that button.

## Check it

Commit first. The suite tests the committed `HEAD`, not your edits.

```powershell
blood run rakt.run.bench.main                 # portable checks, no window
blood run rakt.run.bench.main -- --windows    # adds the release and hardware checks
```

The second command opens windows and takes the focus. Leave the desktop alone, run nothing else on the graphics card and do one hardware run at a time. Sound checks send silence. The [benchmark guide](benchmarks.md#windows-desktop) explains how to read the reports.

For a quick look at one window, use `.\rakt.exe play bell --smoke` or `.\rakt.exe watch fixtures/ember.rkt --smoke`. Each ends by itself after a line such as `Presented 60 frames, tick 50, focus true`. The tick depends on speed.

To check one package, build it in the folder that `rakt.windows` printed.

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

The clip comes from ordinary play on Windows 11 at `2bbb1fd`. A test build used a Blood layer around [the WinMM output](../examples/consumer/waveout) to copy the game's own PCM on successful `waveOutWrite` calls. It recorded no microphone or desktop audio. The player presented 456 frames and confirmed the rescue at tick 343. The device returned all 182,880 stereo frames without a reset, rejected write or shortage. All 365,760 sample values matched [the sea and radio mix](../games/signal/desktop/sea.blood), including the full 28,800-frame call in 120 blocks.

The WAV contains 2.7 seconds of those samples unchanged, at 24 kHz and 16 bits per channel. This checks what WinMM accepted and finished. Speaker volume and sound quality depend on the listening setup. The release has no capture layer.

## What works elsewhere only

The following features use macOS.

- `rakt metal`. It exits 2 and names `d3d12 --json`, its counterpart.
- The GPU courtyard. `play bell`, `play silent` and `watch` draw on the CPU here, so **M** and **V** do nothing.
- `rakt.signal_game`, which is the Mac app. It exits 2. Its Windows counterpart is `LastLight.exe`.
- `rakt.bench` with `--metal`, `--desktop`, `--depot`, `--sustain` or `--sustain-desktop`. Windows refuses these options.
- The app bundles in the [verification journal](status.md) and [Last Light](last-light.md#reproduce).

[Crash capture from a fatal signal](crash-window.md#capture-a-gate-worker-segmentation-signal) needs Linux or macOS. The suite skips that check on Windows.

## Limits

- Hardware runs so far used one Windows 11 PC with two AMD adapters. NVIDIA, Intel and Windows 10 are untested.
- The Direct3D 12 debug layer was unavailable on the test machine. Install the optional Windows feature **Graphics Tools** to include it. The suite reports it as skipped otherwise.
- The CPU games ran in short automated window checks. The [host record](platforms.md#windows-x64--2026-12-30) describes their coverage.
- Last Light has no recording, `watch` or interactive MCP session. `signal_inspect` replays its fixed course.
- Visible MCP was tested with Rakt’s client and the TypeScript MCP SDK 1.32.3 over stdio. Other launchers may handle windows and pipes differently.
- No controller was connected. The suite always skips the sticks and buttons, which need a person.
- The shared benchmark uses silent audio. The [rescue call](#hear-the-rescue) comes from a separate play session.
- The device-loss check removes the device of its own process. A driver reset or an unplugged card was not tried.
- Pictures are compared with the Metal references within [fixed tolerances](../bench/windows_images.blood). They are not identical.
- `--bench` waits for the GPU after each frame and presents nothing. It does not measure the frame rate on screen.
- No Windows job runs in CI. Windows on ARM64 was not tried.
