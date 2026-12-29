# The service room

[Room](../examples/consumer/ferrycheck/service_room.blood) · [Light](../examples/consumer/ferrycheck/service_light.blood) · [Reader](../examples/consumer/ferrycheck/service_read.blood) · [Check](../bench/service.blood) · [Story](last-crossing.md)

This is the inside of the locked room in The Last Crossing, drawn on the processor. A player has to see which circuit failed, and that the repair worked, **without relying on color**.

| 300 seconds, at the save | 480 seconds, third breaker reset |
| --- | --- |
| ![A dark room. The third lever of five hangs down and its lamp is out](evidence/service-before.png) | ![The same room lit. All five levers stand up, and the pier lamp shines outside](evidence/service-after.png) |

[Watch the reset with sound](evidence/service-room.mp4). The lever moves at 1.5 s, the power returns at 2.0 s and the music changes on the next bar, at 2.5 s.

## What tells a player

| Sign | Failed | Repaired |
| --- | --- | --- |
| Third lever | Hangs down, the others stand up | Stands up |
| Lamp over the lever | Dark, the others are lit | Lit |
| Name plate | Washed blank, as the clerk says | Still blank |
| Tube over the board | Dark | Lit |
| Pier lamp in the window | Dark | Lit |

## Run it

In an [exported SDK](last-crossing.md#run-the-check):

```sh
blood run ferrycheck.service_room --release
blood run ferrycheck.service_room --release -- --captures
```

The first command draws both pictures at 320 × 180, runs every check below and prints the figures as JSON. It is the **The service room** row in the [shared suite](benchmarks.md). The second does the same at 640 × 360, which gives the figures in the table below, and adds 144 frames and the sound of the clip in `service-results`. FFmpeg only joins them:

```sh
cd service-results
ffmpeg -framerate 24 -i frame-%d.png -i sound.wav -map_metadata -1 -c:v libx264 -pix_fmt yuv420p -crf 20 -c:a aac -b:a 128k -movflags +faststart service-room.mp4
```

Both pictures share the camera, the exposure and the random numbers of each dot. The state comes from the real route. The game talks to the clerk, unlocks the door, saves, loads that save into a new world and resets the breaker. The room looks only at the lamp in that world. A route without the save and load must give the same states.

## Can the fault be seen without color?

A reader gets only the brightness of each dot and the places of the five breakers. It compares each breaker with the other four. A middle correlation under 0.5 stands out, and the rest must reach 0.7. An answer counts only when all five scores keep to this, because a blank picture has no single odd breaker either.

At 640 × 360:

| Picture | Breaker 1 | 2 | 3 | 4 | 5 | Answer |
| --- | --- | --- | --- | --- | --- | --- |
| Save, 300 s | 0.74 | 0.82 | **−0.12** | 0.79 | 0.77 | Breaker 3 |
| Repaired, 480 s | 0.85 | 0.88 | 0.90 | 0.86 | 0.73 | None |

| Control | Result |
| --- | --- |
| Both pictures as seen with each of three kinds of color blindness, from [`rakt.hue`](color-vision.md) | Same answers, with all five scores inside the limits |
| A blank picture, or one with two hanging levers, in place of each simulated repair | Refused 6 of 6 |
| The fault moved to each of the five breakers, always at 320 × 180 | Found 5 of 5 |
| The tube, the board and the pier lamp | All brighter after the repair |
| The sound against a request for the dark music again | The same until the bar at 2.5 s, different from there |
| A bad design, where only the color of breaker 3 changes and every dot keeps its brightness | Missed, as it should be |

Both limits were set before the first run. The first version missed 0.7, so four things changed and the limits did not. The reader now takes the middle of the four values and not their mean, because the failed breaker pulled down the mean of the sound ones. The camera moved toward the board, the levers stand closer to their plates and the battery lamp sits further off the wall.

This shows that the information is in the picture. It does not show that a person finds it. Nobody new to the game has tried.

## How it is lit

Three lights with a size come from [`rakt.panels`](panels.md): the window, a battery lamp and the tube. [`rakt.heavens`](sun-moon-stars.md) gives the sun and moon for a winter evening, and the moon brightens the cloud. It is raining, so no stars are drawn. The cables are bent along [curves](curves.md), and the music uses [`rakt.score`](music-on-the-beat.md).

Every dot averages four rays from the eye, and each gathers one bounce from 16 directions. A single bounced ray is capped, which removes white specks beside the tube and a little of its light.

Light from circuit 3 is stored apart from the rest. The clip can then dim the lamps without drawing the room again. They sag once and settle, which keeps far from three flashes a second.

## Engine gaps

| Gap | What the room does instead |
| --- | --- |
| `rakt.panels` has no shadows | Asks `rakt.rays` for nine points on each light |
| `rakt.bounce.trace` takes no `rakt.panels` light and finds a glowing surface only by chance rays. It gives one sum, so circuit 3 cannot stay apart | Follows its own rays for one bounce |
| `rakt.heavens` gives directions and no brightness of a cloudy night | Uses its own small formula, tuned by eye |
| No call writes a `rakt.ui.Picture` as PNG | Packs the rows itself |
| `rakt.pixels.label` draws only on a canvas of 320 × 180 | Draws the names there and reads them back for each plate |

## Limits

- Still pictures and a clip. There is no live play, no window and no Metal or Vulkan path, and nothing was timed on a Mac.
- One fixed camera inside the room. The door, the street, the clerk and visible rain are not part of it.
- The clerk's lines are in the report and not drawn on the picture.
- Nobody has judged the music by ear.
