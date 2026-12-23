<div align="center">
  <img src="brand/rakt.svg" alt="RAKT — Written in Blood." width="430">
</div>

# Rakt Engine

An agent-first game engine in Blood that lets you play a bug back, inspect the cause and test a fix with the same inputs.

**Pre-alpha** · Apple Silicon macOS · [MIT](LICENSE) · [Engine checklist](ROADMAP.md#engine-checklist) · [Verification journal](docs/status.md)

<p align="center">
  <img src="docs/evidence/ember.gif" width="720" alt="Ember replay. A spark flies between five drifting lights over a rainy mountain valley and wins."><br>
  <em>Ember · A winning input replay rendered by the engine. Silent clip.</em>
</p>

## Try it

Use [Anomaly Blood 0.0.19](https://github.com/anomalyco/blood/releases/tag/v0.0.19) and Xcode Command Line Tools. Keep the standard library beside the compiler. No model or network is needed at runtime.

```sh
git clone https://github.com/notakshayp/rakt.git
cd rakt
blood test
blood build -o rakt
```

| Play a demo | Connect an agent |
| --- | --- |
| `./rakt play ember` | `./rakt mcp --project .` |
| `./rakt play gate` | `./rakt mcp --project . --visible` |
| [Ember game rules](games/ember.blood) | [Setup, tools and CLI fallback](docs/agent.md) |

In **Ember**, press Space and fly with the arrows or WASD. Follow the golden ring to collect five drifting lights before the rain drains your flame. In **Gate**, walk right onto the plate. Use P to pause, N to step, R to restart and Esc to quit. In a visible MCP session, T takes control and pauses. Press P to play and T again to return control.

## Why won’t the gate open?

| Before · filtered contact | After · gate opens |
| --- | --- |
| ![Player on the plate with the bars down](docs/evidence/broken-40.png) | ![Same player and tick with the bars up](docs/evidence/gate-40.png) |
| Mask 2 excludes the player | Mask 1 admits the player |

Both captures use seed 7, the same camera and the same 40 ticks. The agent found the overlap, restored the spawn checkpoint, changed one layer bit and repeated the inputs. The door opened at tick 30.

```sh
./rakt scenario run gate --json --record
./rakt replay out/gate.rkt --verify
./rakt session --json < fixtures/investigate.jsonl
./rakt capture fixtures/ember.rkt 65
```

Open [compare.html](docs/evidence/compare.html) locally for a draggable comparison. Read the [actual MCP transcript](docs/evidence/investigation.jsonl) or [reproduce the experiment](docs/status.md). The `broken` fixture deliberately exits 1.

The current engine draws 2D scenes on the CPU. 3D, a full Watch workspace, persistent scene editing and a second desktop backend are on the [roadmap](ROADMAP.md).

[Architecture](docs/architecture.md) · [Platforms](docs/platforms.md) · [Blood policy](docs/blood-policy.md) · [Contributing](CONTRIBUTING.md)
