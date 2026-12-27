# Last Move

Chess in a study at dusk. You play white against an opponent you never see. The sun goes down as the game goes on, until only the candle is left. Made with the rakt engine, in Blood.

## Play on a Mac

You need a Mac with an Apple chip and macOS 15 or later.

1. Download `Last-Move.dmg` from the [releases](https://github.com/notakshayp/rakt/releases) and open it.
2. Drag **Last Move** to your Applications.
3. The app is not signed with a paid Apple certificate, so macOS stops it the first time. Open **System Settings**, **Privacy & Security**, scroll down and choose **Open Anyway**.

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

The room is drawn as games do it. The graphics chip draws the triangles, with simpler shapes for what is far away. The window, the sun and the candle each have pictures of what they can see, which give soft shadows. Light that has bounced is worked out once at the start and kept fresh as the sun sinks. Glass and metal follow real rays. The sharp picture grows out of several smaller ones, and its size follows from what the device can do in time. When nothing moves the graphics chip rests.

**Photo mode** in the menu follows real light through the whole room instead. It needs a minute or more without moving.

## Play on Linux

Unpack `Last-Move-linux-x86_64.tar.gz` and start `play.sh`. It needs Vulkan 1.3, `glslangValidator` (package `glslang-tools`), ALSA and X11, and a graphics card to be fluent. It has no music yet, and the wheel and the right button take the place of the trackpad.

## Build it yourself

`.github/workflows/last-move.yml` holds every step, for a Mac and for Linux. The models are not in this repository. [CREDITS](CREDITS.md) says who made them.

## Limits

- The opponent has three strengths, chosen in the menu. None of them is a master.
- There is no way yet to save a game, take back a move or play black.
- Not tried on Windows.
