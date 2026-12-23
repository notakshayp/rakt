# Watch takeover at tick 280

| Before | After |
| --- | --- |
| ![Human paused with the incorrect P Pause prompt](takeover-before-280.png) | ![Human paused with the corrected P Resume prompt](takeover-after-280.png) |

Both images show the same panorama replay at seed 7, tick 280, with the recorded first-person camera and the 320 × 180 CPU renderer. The player just pressed T. The game paused, and P now offers to resume. N, B, R and C remain available.

Run from the repository root with Blood 0.0.19. On Linux use `blood build rakt.headless -o rakt` for the first command.

```sh
blood build -o rakt
./rakt scenario run panorama --json --record
blood build rakt.mac.takeover_example -o out/takeover
./out/takeover
cmp out/takeover-280.png docs/evidence/takeover-after-280.png
```

The [capture entry](../../platform/strip.blood) verifies the tape, seeks and transfers control before drawing the in-game caption and strip. The earlier image uses that same entry with the strip from [4eb318a](https://github.com/notakshayp/rakt/commit/4eb318a). The images exclude the desktop and window title.

To check the title on Mac, run `./rakt watch out/panorama.rkt`, press Space and take over with T. The title should show **P resume**. Press P and it should show **P pause**. Press F to see **CPU lens**, **F return** and **Esc quit**. Press F again to return to the game.
