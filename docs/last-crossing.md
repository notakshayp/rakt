# The Last Crossing

The last ferry is holding off the landing in the rain. The night clerk has a service key and a dark pier. A player must find the circuit breaker and get back to the rail to signal the boat.

[Watch the route with sound](evidence/ferry-route.mp4) · [Open the control map](#play) · [Reproduce the measurements](#measure-the-walk) · [Issue #341](https://github.com/notakshayp/rakt/issues/341)

![The night clerk offers the key on the wet ferry landing](evidence/ferry-walk-3600.png)

The guided walk takes ten minutes at 30 steps per second. You can take over at any point. A person who knows the way can finish faster. The small four-action reference still jumps between the following story times.

| Story time | Input | Expected state |
| --- | --- | --- |
| 0 s | Open the landing | Locked door, unlit lamp, no key |
| 120 s | Ask the clerk at the rail | The clerk hands over the key |
| 300 s | Unlock the service room 24 m away | Door open, lamp still dark. Save here. |
| 480 s | Reset the third breaker | Lamp lit, boat still waiting |
| 600 s | Signal from the rail | The clerk confirms the boat saw the signal |

## Run the check

Use Blood 0.0.19. Run from the root of the revision you want to check.

```sh
set -e
blood test -k ferry
stage=$(mktemp -d)
git archive HEAD examples/consumer | tar -xf - -C "$stage"
root="$stage/examples/consumer"
git archive HEAD LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal | tar -xf - -C "$root/kit"
cd "$root"
blood test -k ferry
blood run ferrycheck.main --release
```

Read the four `routes` in the JSON result. For each machine model the first route runs uninterrupted and the second starts a fresh world halfway through. The five observations in `beats`, including the clerk's caption text, must match across all four routes. The [shared suite](benchmarks.md) also checks the times and transitions against an independent schedule.

[Street setup](../examples/consumer/ferrycheck/street.blood) uses public editor commands to author two prefabs and place a service door and lamp. It reopens the editor log and builds a runtime world. Each input must be within one metre of its target. The test supplies positions directly. The continuous walk uses these same objects and actions. The [offline service room](service-room.md) keeps the original ray-traced pictures, repair clip and visibility tests.

[Checkpoint code](../examples/consumer/ferrycheck/checkpoint.blood) uses a memory filesystem with the engine's [save slots](saves.md). It stores the key and the two object values, then resolves their stable IDs in a new world. It rejects a stale write, missing object, prematurely lit lamp and different game content. The three rejected restores must leave the destination unchanged. The playable version uses the same schema and validation with the system filesystem.

## Budgets before art

The fanless class targets 1280 × 720. These are the [proposed allowances](https://github.com/notakshayp/rakt/issues/341), in decimal MB. CPU and GPU work can overlap.

| System | CPU ms | GPU ms | MB |
| --- | ---: | ---: | ---: |
| Street, doors and visibility | 3 | 8 | 225 |
| Clerk and animation | 2 | 4 | 100 |
| Lamps and shadows | 1 | 6 | 110 |
| Rain and reflections | 1 | 5 | 85 |
| Sound, menus, captions and saves | 2 | 3 | 80 |
| Total | 9 | 26 | 600 |

The [consumer](../examples/consumer/ferrycheck/main.blood) passes two reference settings to `rakt.afford.plan`. The [Fanless Air and Phone models](machine-budgets.md) both target 30 Hz. The Air can select the full street allowance above. The smaller model selects a reduced setting with assumed allowances of 6 ms CPU, 18 ms GPU and 280 MB. The setting stays outside the game rules. Neither model measures device performance or draws pictures.

The hardware target remains a 20-minute run on a physical MacBook Air, two consecutive loops at 30 Hz with p95 at most one display period and cold start ≤ 5 s. Record peak memory, hitches and thermal state. Weekly hardware checks and sessions with five first-time players remain open.

## Play

Stay in the exported consumer directory from [Run the check](#run-the-check). The game needs the two WAV files under `ferrycheck/sound`. No repository root or engine checkout is needed at runtime.

| Host | Command |
| --- | --- |
| Foreground Apple silicon session | `blood run ferryair.main --release` |
| Linux x86-64, Vulkan 1.3, X11 and ALSA | `blood run ferryport.main --release` |
| Same Linux host without speakers | `blood run ferryport.main --release -- silent` |

The Linux build uses the existing Vulkan and ALSA packages. Install their development libraries and X11 headers as described in [Linux Vulkan](linux-vulkan.md). The new device call is `vkCmdCopyBufferToImage`. The Mac uses the existing Metal blit and display queue plus `thermalState`, `setLoops:` and `setVolume:`. It requires a native arm64 executable. Both hosts draw a 640 × 360 pixel street. [Direct conversion](../engine/picture_layers.blood) writes each source pixel as two opaque BGRA8 pixels on two adjacent rows of the 1280 × 720 upload buffer. This removes a separate 3,686,400-byte enlarged picture and the second pass over it during play. The CPU animates the scene. The GPU handles the transfer and presentation.

![Title screen with walk, guide, resume and three settings](evidence/ferry-menu.png)

| Key | Action |
| --- | --- |
| Space or S on the menu | Start or continue |
| A / D or left / right | Walk. Hold to move, tap to select a breaker. |
| W / A / S / D or arrows | Select a cable tile |
| Space | Read a notice, talk, test, turn a tile, reset or signal |
| G | Begin the ten-minute guide again. Movement or Space takes control. |
| P | Pause or resume |
| R | Open the most recent service-room checkpoint in a new world |
| C / M / F | Toggle captions, sound and extra reflections, glow and rain |
| Escape | Quit |

The guide follows the same commands as the player. It also sets a slower walking pace to allow time to read. The settings last until exit. Pausing freezes the story. The Mac stops active clips when paused. Ongoing speech can be read in the caption on return.

### Find the cable

The clerk is at the rail, 60 m to the right of the starting point. Test A, C and B, then take the key to the door past the red shutters. The game saves on entry. Start at IN. Rotate pieces to connect all fifteen across the first row, back along the second and out through the third. The illuminated path and the bar below the board show how far power has reached. Select the raised breaker with no light, then return to the rail and raise the lantern. The live panel uses the [same five switches](../examples/consumer/ferrycheck/service_room.blood) as the slower reference.

| At the checkpoint, 300 s | After the repair, 480 s |
| --- | --- |
| ![Third switch raised, window dark](evidence/ferry-walk-9000.png) | ![Switch down, line connected and pier light visible](evidence/ferry-walk-14400.png) |

The checkpoint is a room start, so loading it resets any work on the board. The game alternates two generations of slot 1 in `crossing-save`. A damaged envelope can fall back to a valid generation. Only a verified room with a key, open door and dark lamp may replace the active world. A failed save leaves the walk playable. Save and recovery messages appear below the top bar for 120 frames, four seconds at 30 Hz. They expire even when the game is paused. The bottom two lines stay available for the clerk, cable hints and movement controls. The command-line proofs use a separate slot in `crossing-results`. To test recovery across processes, reach the room, quit, relaunch in the same directory and press R.

| A damaged checkpoint falls back to the previous save | Press C to see the cable hint while the message is visible |
| --- | --- |
| ![The clerk gives directions while the recovery message appears above the panel](evidence/ferry-recovered.png) | ![The hint and controls remain visible with captions off](evidence/ferry-hint.png) |

These are 1280 × 720 window captures from the Linux software Vulkan host with one good save and one damaged generation. Run `blood test -k ferry` in the exported consumer to exercise this case on an in-memory filesystem, a missing save while walking and expiration while paused.

## Measure the walk

Run these from the same export. Use the release executable for memory readings to keep compiler memory out of the measurement.

```sh
blood run ferrycheck.crossing --release
blood run ferrycheck.pictures --release
blood build ferrycheck.journey --release -o ferry-frames
./ferry-frames sample
./ferry-frames transfer
./ferry-frames
```

* `crossing` repeats two laps with both detail settings and with and without two disk reloads. Each 36,000-step pair moves on 19,200 steps. All eight laps must speak the eight cues in order. Every step checks the two editor objects, key and signal against the independent clock. The digest includes position, step, direction, cable orientations, relay, switch and cue state. It must be identical across all laps.
* `pictures` writes 19 PNGs, including three matched high and low pairs and the menu. The image immediately after reloading must equal the room image before unloading. The [low](evidence/ferry-low-3600.png) and [high](evidence/ferry-walk-3600.png) settings change the same view at the clerk.
* The [shared suite](benchmarks.md) runs the old observations, the continuous input check, `sample` and `transfer`. Sampling draws the first step and every 120th step of each lap. It mixes 800 mono samples for each of those 302 images. The full command renders all 36,000 images and 28,800,000 samples without sleep, display or audio hardware. CPU work includes frame construction, mixing and checkpoints. File encoding, digest checks, device upload and display waits are outside that timer. Launch ends when the first CPU frame is mixed.
* `./ferry-frames reel` also writes 1,868 selected game frames and `route.wav`. The [review clip](evidence/ferry-route.mp4) makes cuts between unaccelerated excerpts, including the last line after the signal. Rebuild it in `crossing-results` with the following command.

```sh
ffmpeg -framerate 30 -i frame-%d.png -i route.wav -vf scale=1280:720:flags=neighbor \
  -pix_fmt yuv420p -c:v libx264 -crf 18 -preset veryfast -maxrate 1140k -bufsize 1640k \
  -c:a aac -b:a 112k -movflags +faststart ferry-route.mp4
```

### Compare the two conversions

`./ferry-frames transfer` samples one lap at high detail and one at low detail. For each of the 302 stages the game times enlargement followed by packing, then compares it with direct packing. The order alternates every frame. It checks every byte outside the timers and refuses a mismatch. Each of [three release runs](evidence/ferry-transfer.json) on shared Linux x86-64 with Blood 0.0.19 matched 278,323,200 pixels.

| Run | Two passes p50 / p95 in ms | Direct p50 / p95 in ms |
| --- | ---: | ---: |
| 1 | 3.293 / 21.360 | 1.076 / 4.324 |
| 2 | 3.454 / 17.700 | 1.095 / 5.406 |
| 3 | 3.389 / 22.966 | 1.108 / 6.066 |

Other builds were running on this machine. The measurements isolate CPU pixel conversion and exclude scene drawing, sound, device upload and display waits. Use the foreground test to assess the full frame budget.

### Display runs

On Linux, `blood run ferryport.main --release -- check` requests the validation layer, draws 60 frames and samples the X11 window ten times. Keep it visible at the original size. Expect 9,216,000 matching pixels and two refused upload shapes. Use `sustain` instead of `check` for two uninterrupted, paced laps with no screenshots. Both checks send samples through the ALSA null device. Each completion time ends after the Vulkan presentation request. A physical refresh or speaker output cannot be inferred from this result.

On an Apple silicon MacBook Air, coordinate a single timed scene with the maintainer. Build once with `blood build ferryair.main --release -o ferry-air` and run `./ferry-air sustain` in the foreground. Keep the window uncovered and record the revision, hardware, power mode and OS. Expect 36,000 GPU measurements, 35,999 adjacent drawable intervals, no missing receipts or focus losses and 41 thermal readings taken every 30 seconds and at the end. Heat codes 0 through 3 mean nominal, fair, serious and critical. A timeout stays missing. The summary separates complete data from meeting the 9 ms CPU, 26 ms GPU, 33,334 µs display p95, five-second launch and 600 MB limits. Launch includes game setup through the first display receipt. The CPU figure includes frame preparation and texture upload. The GPU figure covers the copy. Each lap uses the same input sequence and makes one real checkpoint.

The [display period](../engine/presentation.blood) accounts for integer timestamps. One ideal second at 30 Hz has twenty 33,333 µs intervals and ten 33,334 µs intervals. Its p95 is 33,334 µs with no misses. The clock regression adds one missed refresh in 30, which increments the miss count, then two in 30, which also fails p95. Linux counts queue completion intervals using the same rounding rule in nanoseconds. These checks exercise timestamp arithmetic and do not establish hardware performance.

### Scope and follow-up

The street and characters are original pixel art constructed in Blood. Sound generated the eight spoken lines and a recording of rain, water and traffic. The two mono 24 kHz WAV files are included with this contribution. The game adds door and relay noises. The Mac triggers decoded clips and loops the ambience locally. The offline and Linux paths mix exact simulation blocks. The clip demonstrates the offline path.

* [#341](https://github.com/notakshayp/rakt/issues/341) still needs weekly Air measurements and five people who have never seen the route. Offer the controls without the solution, record time to the key, door, reset and signal, and note where each player needed help. Record results without personal details.
* [#3](https://github.com/notakshayp/rakt/issues/3), [#163](https://github.com/notakshayp/rakt/issues/163) and [#164](https://github.com/notakshayp/rakt/issues/164) track realistic 3D, lighting and surfaces. This is a stylized side view. The cable panel uses an inexpensive drawing of the room.
* [#215](https://github.com/notakshayp/rakt/issues/215) tracks speech-driven mouth motion. The clerk uses a talking pose. [#305](https://github.com/notakshayp/rakt/issues/305) and [#306](https://github.com/notakshayp/rakt/issues/306) track full-range and spatial audio. [#327](https://github.com/notakshayp/rakt/issues/327) tracks physical machine history.

![The restored landing and last boat](evidence/ferry-walk-18000.png)
