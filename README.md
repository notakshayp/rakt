<p align="center">
  <img src="brand/rakt.svg" alt="RAKT. Written in Blood." width="410">
</p>

# Rakt Engine

A game engine written in Blood. Play a scene, give an agent the same controls, rewind a bug and verify the fix.

**Pre-alpha** · [MIT](LICENSE) · [Engine checklist](ROADMAP.md#engine-checklist) · [Agent guide](docs/agent.md) · [Verification journal](docs/status.md)

[![Last Light. Sunset over a rescue buoy and pine-covered coast](docs/evidence/signal-0.png)](https://github.com/notakshayp/rakt/raw/main/docs/evidence/last-light.mp4)

**Last Light** · [Watch sunset with sound ↗](https://github.com/notakshayp/rakt/raw/main/docs/evidence/last-light.mp4) · [Watch night with sound ↗](https://github.com/notakshayp/rakt/raw/main/docs/evidence/last-light-night.mp4) · [Reproduce the benchmark](docs/last-light.md)

Steer through the swells toward the red light. When the buoy comes within six metres, press **Space**. Listen for the radio reply and watch the light change on the water.

[![A lighthouse beam sweeps through the mist above moonlit water](docs/evidence/signal-night-0.png)](https://github.com/notakshayp/rakt/raw/main/docs/evidence/last-light-night.mp4)

## Try it

Install [Anomaly Blood 0.0.19](https://github.com/anomalyco/blood/releases/tag/v0.0.19) with its standard library and Xcode Command Line Tools on Apple Silicon. From a trusted checkout, run the following commands.

```sh
git clone https://github.com/notakshayp/rakt.git
cd rakt
blood test
blood build -o rakt
./rakt play
```

| Action | Controls |
| --- | --- |
| Look around independently of the boat | **Left-drag** or **arrow keys** · **C** faces forward |
| Switch between sunset and night | **N** |
| Accelerate or reverse · steer left or right | **W / S** · **A / D** |
| Confirm rescue when prompted in the title bar | **Space** |
| Start again · quit | **R** · **Esc** |

Last Light requires Metal. For a CPU scene, run `./rakt play bell --cpu`. On Linux x86-64 build with `blood build rakt.headless -o rakt` and use the headless commands below.

## What the engine renders

| Distress signal | Rescue confirmed |
| --- | --- |
| ![Red lamp above the breaking swell](docs/evidence/signal-off-390.png) | ![Green reply reflected in the same wave](docs/evidence/signal-390.png) |

Both images use the same camera and wave phase at 6.5 seconds. Only the rescue flag changes. Four waves drive the buoy's height and tilt. Foam gathers at its base and breaks up across crests. At night the lighthouse sweeps a finite beam through the mist.

![The near shoreline, pine branches and rock at the waterline](docs/evidence/signal-shore.png)

The coastline, sky and sea come from a [procedural Metal shader](games/signal/signal.metal). Fine water detail fades with distance. The scene uses no imported texture sets. Mesh LOD, skinned characters and refractive caustics remain open. [See the measurements and limits](docs/last-light.md).

## Inspect a run

```sh
./rakt scenario run signal --json
./rakt mcp --project .
```

Call `signal_inspect` with `{}` to reproduce the [six checkpoints](docs/evidence/signal-route.json) without a GPU. This read-only route uses the same steering and throttle as the videos. For interactive MCP control, pixel picking, rewind and replay, use **The Fourth Bell**. [See the 40 calls that diagnosed a stuck gate](docs/evidence/lookout.jsonl).

## More engine demos

| Feature | Try it | Evidence |
| --- | --- | --- |
| Wet stone, shadows, reflections and distance-based sound | `./rakt play bell` · W/S walk, A/D turn, Space rings the bell | [Courtyard walk with audio](https://github.com/notakshayp/rakt/raw/main/docs/evidence/metal.mp4) · [Live timing](docs/platforms.md#courtyard-frame-pacing) |
| CPU and Metal, detail and depth of field | In the courtyard press **M** for backend, **H** for detail, **F** for a still | [Lens comparison](docs/evidence/lens.html) · [Five inspection views](docs/regression-gallery.md) |
| Gravity, bounce, collision masks and triggers | `./rakt demo bounce` · `./rakt demo contacts` | [Physics clips](docs/regression-gallery.md#gravity-and-bounce) |
| Replay, bookmarks and handoff | `./rakt watch fixtures/ember.rkt` | [Take control](docs/evidence/takeover.md) |
| An independent game with its own mesh, camera and shader | [Build Prism](docs/metal-consumer.md) | [Orbit clip](https://github.com/notakshayp/rakt/raw/main/docs/evidence/orbit.mp4) · [GPU check](docs/evidence/prism.json) |

Open [the gallery](docs/evidence/index.html) locally for video playback and comparisons. Every screenshot above comes from the engine.

[Architecture](docs/architecture.md) · [Platforms](docs/platforms.md) · [Blood policy](docs/blood-policy.md) · [Contributing](CONTRIBUTING.md) · [Roadmap](ROADMAP.md) · [Notices](THIRD_PARTY_NOTICES.md)
