<p align="center">
  <img src="brand/rakt.svg" alt="RAKT. Written in Blood." width="410">
</p>

# Rakt Engine

A game engine written in Blood where a person and an agent can play the same scene, rewind a bug and prove a fix.

**Pre-alpha** · Apple Silicon macOS · Headless Linux x86-64 · [MIT](LICENSE) · [Engine checklist](ROADMAP.md#engine-checklist) · [Test results](docs/status.md)

<p align="center">
  <a href="docs/evidence/ember.mp4"><img src="docs/evidence/ember.gif" width="720" alt="A spark crosses a rainy mountain valley, collects five moving lights, and wins."></a><br>
  <strong>Ember</strong> · CPU-rendered gameplay from a recorded input sequence<br>
  <a href="https://github.com/notakshayp/rakt/raw/refs/heads/main/docs/evidence/ember.mp4">Video with sound ↗</a> · <a href="https://github.com/notakshayp/rakt/raw/refs/heads/main/docs/evidence/ember.wav">Five pickup chimes ↗</a> · <a href="docs/evidence/flight.jsonl">41 agent calls</a>
</p>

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
| `./rakt play ember` | `./rakt mcp --project .` |
| `./rakt watch fixtures/ember.rkt` | `./rakt mcp --project . --visible` (Mac) |
| [Game rules](games/ember.blood) | [Setup, tools and CLI fallback](docs/agent.md) |

**Space** starts Ember. Fly with **WASD** or the **arrows**. Follow the gold ring and collect five lights before the rain puts you out. **P** pauses, **N** steps, **R** restarts and **Esc** quits.

## Engine demos

Each preview below came from the engine. Open [the local gallery](docs/evidence/index.html) after cloning for playback with sound and a draggable gate comparison. The commands write their results into `out/`.

### Gravity and bounce

<img src="docs/evidence/bounce.gif" alt="Two drops from 100 pixels. The red ball settles after three impacts and the green after twelve." width="640">

Same height, same gravity. Both hit the floor on tick 35. Changing the bounce coefficient from 0.35 to 0.80 changes the first rebound from 12 to 64 pixels. This is a vertical floor-contact test. [Motion code](engine/drop.blood) · `./rakt demo bounce`

### Collisions and triggers

<img src="docs/evidence/contacts.gif" alt="Two identical hitboxes move right. The upper player is blocked by the door and the lower player passes through." width="640">

The white square is the player’s hitbox. At tick 30 it touches both plates. The upper plate ignores the player’s layer and the lower plate lifts its gate. Both players keep moving right. One stops at x=220 and the other reaches x=272. Shown at half speed. [Contact code](engine/motion.blood) · `./rakt demo contacts`

### 2D drawing, particles and sound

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

The current engine is 2D. Independent session attachment, general rigid bodies, 3D rendering, spatial sound, a scene editor and *The Fourth Bell* are [on the roadmap](ROADMAP.md).

[Architecture](docs/architecture.md) · [Platforms](docs/platforms.md) · [Blood policy](docs/blood-policy.md) · [Contribute](CONTRIBUTING.md) · [Starter issues](https://github.com/notakshayp/rakt/labels/good%20first%20issue)
