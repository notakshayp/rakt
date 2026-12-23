<p align="center">
  <img src="brand/rakt.svg" alt="RAKT. Written in Blood." width="410">
</p>

# Rakt Engine

A game engine written in Blood where a person and an agent can play the same scene, rewind a bug and prove a fix.

**Pre-alpha** · Apple Silicon macOS · Headless Linux x86-64 · [MIT](LICENSE) · [Engine checklist](ROADMAP.md#engine-checklist) · [Test results](docs/status.md)

<p align="center">
  <a href="https://github.com/notakshayp/rakt/raw/refs/heads/main/docs/evidence/metal.mp4"><img src="docs/evidence/metal-0.png" width="960" alt="A brass bell hangs above a rain-soaked stone path in the Western Ghats. Beyond it, a wooden gate guards a shelter."></a><br>
  <strong>The Fourth Bell</strong> · Live Metal courtyard · <a href="https://github.com/notakshayp/rakt/raw/refs/heads/main/docs/evidence/metal.mp4">Watch the 9.5-second walk with sound ↗</a> · <a href="docs/evidence/lookout.jsonl">Read the agent run</a>
</p>

Look left over the gorge. Walk to the brass bell, ring it and slip under the rising gate. The shelter is marked by a brass sun. RAKT builds the scene from triangles and synthesizes the sound in Blood. This is the first courtyard of a longer game.

## Try it

Use [Anomaly Blood 0.0.19](https://github.com/anomalyco/blood/releases/tag/v0.0.19) with its standard library and the host compiler tools. On Mac install Xcode Command Line Tools. On Linux replace the build command with `blood build rakt.headless -o rakt`. No model, login or network is needed to play.

```sh
git clone https://github.com/notakshayp/rakt.git
cd rakt
blood test
blood build -o rakt
```

| Play on Mac | Connect an agent |
| --- | --- |
| `./rakt play bell` | `./rakt mcp --project .` |
| `./rakt watch fixtures/bell.rkt` | `./rakt mcp --project . --visible` (Mac) |
| [Courtyard rules](games/lookout.blood) | [Setup, tools and CLI fallback](docs/agent.md) |

**W/S** walk forward and back. **A/D** turn. The arrows also work. Press **Space** near the bell, **H** for higher detail and **M** to switch between Metal and CPU. The window title shows the active backend. Start with `./rakt play bell --cpu` to force software rendering. **F** toggles a focused still. **P** pauses, **N** steps, **R** restarts and **Esc** quits.

## Engine demos

Each preview below came from the engine. Open [the local gallery](docs/evidence/index.html) after cloning for playback with sound and a draggable gate comparison. The commands write their results into `out/`.

### Prism · Bring your own game to Metal

[![Amber crystals above an island at twilight](docs/evidence/prism-0.png)](https://github.com/notakshayp/rakt/raw/main/docs/evidence/orbit.mp4)

[Watch the camera orbit](https://github.com/notakshayp/rakt/raw/main/docs/evidence/orbit.mp4) · [Build a separate Blood package](docs/metal-consumer.md) · [GPU result](docs/evidence/prism.json)

Prism owns its window, camera, indexed mesh and shader. The sample changes the crystal, resizes the drawable, then makes 240 live draws without another mesh upload. The four-second clip uses a separate fixed-step capture. The build includes no courtyard code.

### The Fourth Bell · 3D rendering and audio

| Across the gorge | Under the bell | Inside the shelter |
| --- | --- | --- |
| ![Falls behind a suspension bridge](docs/evidence/gorge.png) | ![Tarnish and rings on the bell](docs/evidence/brass.png) | ![A brass sun between two lamps](docs/evidence/shelter.png) |

A second camera below the path renders reflections. Raindrops disturb them. A light-space depth map casts shadows through the canopy. The bell sings with nine decaying partials. Walk away and the sound fades, then drops again under the roof. The [hero clip](https://github.com/notakshayp/rakt/raw/refs/heads/main/docs/evidence/metal.mp4) replays 540 ticks at a fixed step with the engine’s own audio. The Mac window renders at 720p or 1080p on Metal. The [CPU clip](https://github.com/notakshayp/rakt/raw/refs/heads/main/docs/evidence/lookout.mp4) is an offline CPU render of a real input tape. The live CPU view runs at 320 × 180 or 640 × 360.

```sh
./rakt scenario run panorama --json --record
./rakt watch out/panorama.rkt                 # Mac, press Space
./rakt capture out/panorama.rkt 105 --hd
./rakt audio out/panorama.rkt
```

### Photo mode · the bell in the rain

![Rain beads on engraved brass beneath a marigold garland, the distant gate out of focus](docs/evidence/focus.png)

Press **F** at the start. Look at the water on the bell and the twisted cord above it. Press **F** again to go back. The [lens](engine/lens.blood) renders the same instant from multiple points across an aperture. The gate softens as the brass stays in focus.

[Single sample](docs/evidence/pinhole.png) · [12-sample preview](docs/evidence/aperture.png) · [Drag the comparison locally](docs/evidence/lens.html)

```sh
./rakt photo fixtures/bell.rkt 0 124 65 --hd  # 48 samples, 1280 × 720
```

### How much geometry does this take?

The renderer shares 126,037 static vertices across 62,621 triangles. The sun, reflection and player views reuse the buffers. Keeping the cliffs, bridge and buildings on the GPU reduced the average mesh upload from 1,042,569 to 222,297 bytes per sampled frame. All six Metal captures matched byte for byte. [See the measurements](docs/evidence/stream.json). [Run the comparison](docs/platforms.md#live-metal-courtyard) · [Inspect the camera sweep](docs/detail.md)

| CPU reference at tick 0 | Metal at tick 0 |
| --- | --- |
| ![Reference rendering](docs/evidence/hd-bell-0.png) | ![Metal rendering](docs/evidence/metal-0.png) |

[Drag the divider locally](docs/evidence/renderer.html) · [30 offscreen samples](docs/evidence/gpu.json) · [Open rendering work](https://github.com/notakshayp/rakt/issues/3)

### What can the agent see?

| Base color | Depth · warm is near | Surface groups · bell in gold |
| --- | --- | --- |
| ![Courtyard before atmospheric effects](docs/evidence/albedo-bell-0.png) | ![Path receding from pale gold to blue](docs/evidence/depth-bell-0.png) | ![Gold bell frame and pink gate](docs/evidence/ids-bell-0.png) |

| World-space face normals | Sun visibility · dark means occluded |
| --- | --- |
| ![Upward faces in green](docs/evidence/normals-bell-0.png) | ![Cast shadows under the canopy](docs/evidence/shadow-bell-0.png) |

These CPU views share a camera and a tick. Ask MCP for `pass_capture` with `{"pass":"ids"}` or run `./rakt capture fixtures/bell.rkt 0 --pass ids`. Pick pixel (124, 65) to find the bell. Use the same pixel with `photo_capture` to take a close-up.

**Metal on Apple Silicon** · The [offscreen check](docs/platforms.md#apple-silicon-metal-readback) submitted 50,787 triangles at spawn. Metal and the CPU agreed on 53,695 of 53,706 visible surface IDs and both picked the bell. [Read the result](docs/evidence/metal.json)

### Can an agent tell why the bell rang but the gate stayed shut?

| Disconnected · tick 176 | Connected · tick 176 |
| --- | --- |
| ![Bell swings beside closed bars](docs/evidence/locked.png) | ![Same camera and swing, clear passage to the sun](docs/evidence/lift.png) |

The [client](qa/client.blood) identified the bell from one pixel. It rang it, observed the player blocked at 7.6 m, restored spawn, changed only the connection and repeated the same actions. The player reached 12 m. Both replays verified. [40 calls and responses](docs/evidence/lookout.jsonl) · [Matched views](docs/evidence/bell.html) · [Take over a replay](docs/evidence/takeover.md) · [First render vs today](docs/evidence/lighting.html)

```sh
./rakt session --json < fixtures/lookout.jsonl
```

### Gravity and bounce

<img src="docs/evidence/bounce.gif" alt="Two drops from 100 pixels. The red ball settles after three impacts and the green after twelve." width="640">

Same height, same gravity. Both hit the floor on tick 35. Changing the bounce coefficient from 0.35 to 0.80 changes the first rebound from 12 to 64 pixels. This is a vertical floor-contact test. [Motion code](engine/drop.blood) · `./rakt demo bounce`

### Collisions and triggers

<img src="docs/evidence/contacts.gif" alt="Two identical hitboxes move right. The upper player is blocked by the door and the lower player passes through." width="640">

The white square is the player’s hitbox. At tick 30 it touches both plates. The upper plate ignores the player’s layer and the lower plate lifts its gate. Both players keep moving right. One stops at x=220 and the other reaches x=272. Shown at half speed. [Contact code](engine/motion.blood) · `./rakt demo contacts`

### 2D drawing, particles and sound

<p align="center">
  <a href="docs/evidence/ember.mp4"><img src="docs/evidence/ember.gif" width="720" alt="A spark crosses a rainy mountain valley, collects five moving lights, and wins."></a><br>
  <strong>Ember</strong> · CPU-rendered gameplay from a recorded input sequence<br>
  <a href="https://github.com/notakshayp/rakt/raw/refs/heads/main/docs/evidence/ember.mp4">Video with sound ↗</a> · <a href="https://github.com/notakshayp/rakt/raw/refs/heads/main/docs/evidence/ember.wav">Five pickup chimes ↗</a> · <a href="docs/evidence/flight.jsonl">41 agent calls</a>
</p>

Run `./rakt play ember`. Press **Space** and fly with the arrows or **WASD**. Collect five lights before the rain puts you out.

| Spawn | Second pickup | Win |
| --- | --- | --- |
| ![Ember title](docs/evidence/ember-0.png) | ![Glowing spark with a trail, falling rain and two lights collected](docs/evidence/ember-65.png) | ![Ablaze win screen](docs/evidence/ember-145.png) |

The [320 × 180 renderer](games/monsoon.blood) draws mountain layers, moving rain, glow, particles and a pixel font. The [offline mixer](engine/audio.blood) places a higher chime at each pickup. [Listen to the WAV](https://github.com/notakshayp/rakt/raw/refs/heads/main/docs/evidence/ember.wav) at ticks 21, 50, 79, 109 and 138. Agents can request the same PNG and WAV through `frame_capture` and `audio_capture`.

```sh
./rakt capture fixtures/ember.rkt 65
./rakt audio fixtures/ember.rkt
```

### Watch, rewind and take over

<img src="docs/evidence/watch-44.png" alt="Watch is paused at tick 44. A human question remains attached to tick 45." width="640">

In `./rakt watch`, press **Space** to play, **B** to type a question and **Return** to pin it. Move back one tick with **Left**. The image above reproduces that check. The note stays at tick 45 while the replay returns to 44. Press **T** then **P** to fly a new route, or **R** to reset the recording.

In a visible MCP session the agent can poll `feedback_read` and answer with `chat_post`. **T** returns control. Standalone Watch works offline. Notes live only for the session.

### An agent fixes a gate

| Before · mask 2 filters the contact | After · mask 1 accepts the contact |
| --- | --- |
| ![The player is on the plate with the bars down](docs/evidence/broken-40.png) | ![Same position with the bars raised](docs/evidence/gate-40.png) |

Same seed, camera and 40 ticks at 60 Hz. The [independent client](qa/client.blood) found the overlap, restored the checkpoint, changed one mask in memory and repeated the inputs. It verified the replay twice. [Read all 19 calls](docs/evidence/investigation.jsonl) · [Compare locally](docs/evidence/compare.html)

```sh
./rakt session --json < fixtures/investigate.jsonl
./rakt scenario run gate --json --record
./rakt replay out/gate.rkt --verify
```

Try the negative control with `./rakt scenario run broken --json`. It deliberately exits 1 and reports the closed gate at tick 40. The [replay test](agent/runtime.blood) also changes an input and identifies the first divergent tick.

## What comes next

The bridge is scenery today. The [roadmap](ROADMAP.md) covers the longer three-bell walk, delayed footsteps, skinned meshes, spatial audio, general rigid bodies, agent reattachment and an editor.

[Architecture](docs/architecture.md) · [Platforms](docs/platforms.md) · [Blood policy](docs/blood-policy.md) · [Contribute](CONTRIBUTING.md) · [Starter issues](https://github.com/notakshayp/rakt/labels/good%20first%20issue)
