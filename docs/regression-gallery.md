# Regression gallery

These examples isolate physics, sound, rendering and replay behavior. [Run the engine](../README.md#try-it) first, then use the commands below from the repository root.

## What can the agent see?

| Base color | Depth · warm is near | Surface groups · bell in gold |
| --- | --- | --- |
| ![Courtyard before atmospheric effects](evidence/albedo-bell-0.png) | ![Path receding from pale gold to blue](evidence/depth-bell-0.png) | ![Gold bell frame and pink gate](evidence/ids-bell-0.png) |

| World-space face normals | Sun visibility · dark means occluded |
| --- | --- |
| ![Upward faces in green](evidence/normals-bell-0.png) | ![Cast shadows under the canopy](evidence/shadow-bell-0.png) |

These CPU views share a camera and a tick. Ask MCP for `pass_capture` with `{"pass":"ids"}` or run `./rakt capture fixtures/bell.rkt 0 --pass ids`. Pick pixel (124, 65) to find the bell. Use the same pixel with `photo_capture` to take a close-up.

**Metal on Apple Silicon** · The [offscreen check](platforms.md#apple-silicon-metal-readback) submitted 50,787 triangles at spawn. Metal and the CPU agreed on 53,695 of 53,706 visible surface IDs and both picked the bell. [Read the result](evidence/metal.json)

## Can an agent tell why the bell rang but the gate stayed shut?

| Disconnected · tick 176 | Connected · tick 176 |
| --- | --- |
| ![Bell swings beside closed bars](evidence/locked.png) | ![Same camera and swing, clear passage to the sun](evidence/lift.png) |

The [client](../qa/client.blood) identified the bell from one pixel. It rang it, observed the player blocked at 7.6 m, restored spawn, changed only the connection and repeated the same actions. The player reached 12 m. Both replays verified. [40 calls and responses](evidence/lookout.jsonl) · [Matched views](evidence/bell.html) · [Take over a replay](evidence/takeover.md) · [First render vs today](evidence/lighting.html)

```sh
./rakt session --json < fixtures/lookout.jsonl
```

## Gravity and bounce

<img src="evidence/bounce.gif" alt="Two drops from 100 pixels. The red ball settles after three impacts and the green after twelve." width="640">

Same height, same gravity. Both hit the floor on tick 35. Changing the bounce coefficient from 0.35 to 0.80 changes the first rebound from 12 to 64 pixels. This is a vertical floor-contact test. [Motion code](../engine/drop.blood) · `./rakt demo bounce`

## Collisions and triggers

<img src="evidence/contacts.gif" alt="Two identical hitboxes move right. The upper player is blocked by the door and the lower player passes through." width="640">

The white square is the player’s hitbox. At tick 30 it touches both plates. The upper plate ignores the player’s layer and the lower plate lifts its gate. Both players keep moving right. One stops at x=220 and the other reaches x=272. Shown at half speed. [Contact code](../engine/motion.blood) · `./rakt demo contacts`

## 2D drawing, particles and sound

<p align="center">
  <a href="evidence/ember.mp4"><img src="evidence/ember.gif" width="720" alt="A spark crosses a rainy mountain valley, collects five moving lights, and wins."></a><br>
  <strong>Ember</strong> · CPU-rendered gameplay from a recorded input sequence<br>
  <a href="https://github.com/notakshayp/rakt/raw/refs/heads/main/docs/evidence/ember.mp4">Video with sound ↗</a> · <a href="https://github.com/notakshayp/rakt/raw/refs/heads/main/docs/evidence/ember.wav">Five pickup chimes ↗</a> · <a href="evidence/flight.jsonl">41 agent calls</a>
</p>

Run `./rakt play ember`. Press **Space** and fly with the arrows or **WASD**. Collect five lights before the rain puts you out.

| Spawn | Second pickup | Win |
| --- | --- | --- |
| ![Ember title](evidence/ember-0.png) | ![Glowing spark with a trail, falling rain and two lights collected](evidence/ember-65.png) | ![Ablaze win screen](evidence/ember-145.png) |

The [320 × 180 renderer](../games/monsoon.blood) draws mountain layers, moving rain, glow, particles and a pixel font. The [offline mixer](../engine/audio.blood) places a higher chime at each pickup. [Listen to the WAV](https://github.com/notakshayp/rakt/raw/refs/heads/main/docs/evidence/ember.wav) at ticks 21, 50, 79, 109 and 138. Agents can request the same PNG and WAV through `frame_capture` and `audio_capture`.

```sh
./rakt capture fixtures/ember.rkt 65
./rakt audio fixtures/ember.rkt
```

## Watch, rewind and take over

<img src="evidence/watch-44.png" alt="Watch is paused at tick 44. A human question remains attached to tick 45." width="640">

Run `./rakt watch fixtures/ember.rkt` to replay Ember. Press **Space** to play, **B** to type a question and **Return** to pin it. Move back one tick with **Left**. The image above reproduces that check. The note stays at tick 45 while the replay returns to 44. Press **T** then **P** to fly a new route, or **R** to reset the recording.

In a visible MCP session the agent can poll `feedback_read` and answer with `chat_post`. **T** returns control. Standalone Watch works offline. Notes live only for the session. See the [panorama takeover at tick 280](evidence/takeover.md) for the 3D replay check.

## An agent fixes a gate

| Before · mask 2 filters the contact | After · mask 1 accepts the contact |
| --- | --- |
| ![The player is on the plate with the bars down](evidence/broken-40.png) | ![Same position with the bars raised](evidence/gate-40.png) |

Same seed, camera and 40 ticks at 60 Hz. The [independent client](../qa/client.blood) found the overlap, restored the checkpoint, changed one mask in memory and repeated the inputs. It verified the replay twice. [Read all 19 calls](evidence/investigation.jsonl) · [Compare locally](evidence/compare.html)

```sh
./rakt session --json < fixtures/investigate.jsonl
./rakt scenario run gate --json --record
./rakt replay out/gate.rkt --verify
```

Try the negative control with `./rakt scenario run broken --json`. It deliberately exits 1 and reports the closed gate at tick 40. The [replay test](../agent/runtime.blood) also changes an input and identifies the first divergent tick.

## Art direction

![Concept for a monsoon courtyard overlooking a wooded gorge](reference/monsoon.jpg)

This AI-generated concept is a visual target for the courtyard. It is separate from the game and all benchmark captures. Compare it with the [current Metal frame](evidence/metal-0.png).
