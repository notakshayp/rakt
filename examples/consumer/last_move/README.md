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
| Put a piece back, or leave | Esc |

A pawn that reaches the end becomes a queen. Press 2, 3 or 4 before that move for a knight, a bishop or a castle.

## What you see

Every picture is calculated by following light through the room, with real reflections, glass and soft shadows. While something moves, the game shows a smaller picture and calms its grain. When all is still it builds up a large one, which gets better for as long as you look.

## Play on Linux

Unpack `Last-Move-linux-x86_64.tar.gz` and start `play.sh`. It needs Vulkan 1.3, `glslangValidator` (package `glslang-tools`), ALSA and X11, and a graphics card to be fluent. It has no music yet, and the wheel and the right button take the place of the trackpad.

## Build it yourself

`.github/workflows/last-move.yml` holds every step, for a Mac and for Linux. The models are not in this repository. [CREDITS](CREDITS.md) says who made them.

## Limits

- The opponent plays like a careful beginner.
- There is no way yet to save a game, take back a move or play black.
- Not tried on Windows.
