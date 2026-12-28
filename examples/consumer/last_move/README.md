# Last Move

Chess in a study at dusk. You play white against an opponent you never see. The sun goes down as the game goes on, until only the candle is left. Made with the rakt engine, in Blood.

The review builds are attached to the **Last Move** workflow run for `demo/last-move-fast`. Check the revision before comparing screenshots or timings. The public download can be an earlier version.

## Play on a Mac

You need a Mac with an Apple chip and macOS 15 or later.

1. Open the review build’s `Last-Move.dmg`.
2. Drag **Last Move** to your Applications.
3. The app is not signed with a paid Apple certificate, so macOS stops it the first time. Open **System Settings**, **Privacy & Security**, scroll down and choose **Open Anyway**.

## Play on Windows

Use a 64-bit Windows 10 or 11 PC with an AVX2-capable processor and a Vulkan 1.3 graphics driver. Run `Last-Move-Windows-x64.exe` to install for your account. Windows may show an unknown publisher warning for this unsigned review build. The installer includes the models, SDL, Vulkan loader and compiled shaders. It leaves the graphics driver alone.

Start **Last Move** from the Start menu. F11 toggles full screen. To remove it, use **Settings → Apps → Installed apps** and choose **Last Move**.

## Play on Linux

Unpack `Last-Move-linux-x86_64.tar.gz` and start `play.sh`. It needs Vulkan 1.3, `glslangValidator` (package `glslang-tools`), ALSA and X11. Linux plays sound effects and has no music yet.

## Controls

Select **Play**, press Return or press Space to start. Clicking the picture keeps you on the title screen. Choose **Settings** to change the opponent or photo mode, or to toggle music where available. Select **Back** or press Esc to return to the title. **Quit** closes the game.

| To | Do this |
| --- | --- |
| Pick up a piece, put it down | Click it, then click a square with a coin |
| Look around | Two fingers on the trackpad, or drag with the right button |
| Come closer | Pinch, or turn the wheel |
| Look closely at a square | Point at it and press F |
| Back to your seat | S |
| New game | N |
| Music on or off | M |
| Photo mode | P |
| Put a piece back, or open the menu | Esc |

A pawn that reaches the end becomes a queen. Press 2, 3 or 4 before that move for a knight, a bishop or a castle.

## What you see

The game draws solid surfaces and glass at the window’s pixel dimensions. Picking and projection follow the same aspect ratio. The device adjusts how many lighting samples it computes without changing the size of the picture. Each sample comes from a visible surface. To reuse earlier light during a move, the renderer follows the piece and checks which surface was there before. When the lighting grid is coarse, a moving piece can receive up to 32,768 extra samples. The renderer checks visibility before tracing any extra glass or mirror rays.

The window, sun and candle give soft shadows. The game prepares indirect light at startup, refreshes it in stages after a change, and traces rays through glass and for reflective surfaces. Once the lighting settles, the device stops drawing until something changes. The opponent searches on a separate worker.

**Photo mode** uses the same interactive preview as normal play while you move the camera or a piece. Once the view is still it loads the full meshes and follows paths through the whole room. This separate, slow render fits inside 1280 × 720 and preserves the window’s proportions. It needs a minute or more without moving.

## Check a build

On a Mac, run the installed app from Terminal. The first command saves PNGs and `result.json` at 2560 × 1664. The second opens a window, clicks Play and two squares and turns the camera while the opponent thinks.

```sh
app="/Applications/Last Move.app/Contents/MacOS/last-move"
"$app" check "$HOME/Desktop/last-move-check" 240
"$app" try 60
```

For another display size append `- WIDTH HEIGHT` to the first command, for example `- 2880 1864`. The dash selects the bundled models. Report the Mac model, chip, display size and the actual output and lighting dimensions.

- `frame_ms_middle` and `frame_ms_slow` are the median and 95th percentile of timed frames after startup. `turn_ms_slow`, `move_ms_slow` and `think_ms_slow` cover each activity. A frame taking at least 16.6 ms counts as a miss. `worst_ms` includes the longest timed frame.
- The windowless check measures planning through Metal completion. PNG writing and the separate per-step replays in `parts` happen outside those samples. `gpu_ms_middle` and `gpu_ms_slow` come from Metal’s batch timestamps. The window trial measures event handling through presentation submission and batch completion. `interval_ms_slow` measures the 95th percentile between consecutive completed window frames, including pacing and excluding idle stretches. Neither measures the time a pixel reaches the panel.
- `wide` and `tall` give the output dimensions. `small_wide` and `small_tall` give the last lighting grid. Review a turning frame as well as the final position. A successful game check verifies the moves and final frame. It does not guarantee a frame rate.

On Windows the installed executable accepts `try 600 PATH_TO_PNG`. This opens and resizes the game window, clicks Play and two squares, and saves the title screen, the resulting frame and a text report. On Linux these commands produce matched seated and close views, including a turning frame and the menu.

```sh
./play stills models 1 14 12 0 50 102 strict 2560 1664
./play stills models 1 14 12 70 34 45 strict 2560 1664
```

Each run writes to `last-move`. Save the first set before running the second. Omit the final dimensions for the original capture size. For a sharpness check, append `hold` after the dimensions. This keeps the exact angle of `still-5.png` through the end of the run, saving the settled `still-99.png` in place of the menu. Compare those two images at 100% zoom. Use `photo` in place of `hold` to repeat the turn with photo mode enabled. The fifth moving frame must use the interactive meshes and the full output dimensions.

## Build it yourself

See `.github/workflows/last-move.yml` and `.github/workflows/last-move-windows.yml` for the exact Blood 0.0.19 build, model revision, tests and packaging steps. The models are separate from this repository. [CREDITS](CREDITS.md) names their authors.

The title and installer share the game capture in `last_move_mac/start.png`. Run `./play artwork models artwork` on Linux or `"$app" artwork artwork` on macOS to preview the layouts in the `artwork` directory. The credits and licenses are in `Contents/Resources` inside the Mac app and in `docs` in the Windows and Linux installations.

## Limits

- The opponent has three strengths, chosen in the menu. None of them is a master.
- There is no way yet to save a game, take back a move or play black.
