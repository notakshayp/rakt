<div align="center">
  <img src="brand/rakt.svg" alt="RAKT — Written in Blood." width="540">
</div>

# Rakt Engine

An agent-first game engine in Blood that lets you play a bug back, inspect the cause and test a fix with the same inputs.

**Pre-alpha · headless** · [MIT](LICENSE) · Apple Silicon macOS

Install [Anomaly Blood 0.0.19](https://github.com/anomalyco/blood/releases/tag/v0.0.19) and Xcode Command Line Tools. Keep the standard library beside the compiler.

```sh
git clone https://github.com/notakshayp/rakt.git
cd rakt
blood test
blood build -o rakt
```

| Play a recorded demo | Connect an agent |
| --- | --- |
| `./rakt scenario run ember --json` | `./rakt mcp --project .` |
| [Compiled game rules](games/ember.blood) | [Setup and CLI fallback](docs/agent.md) |

### Why won’t the gate open?

```sh
./rakt scenario run gate --json --record
./rakt replay out/gate.rkt --verify
./rakt session --json < fixtures/investigate.jsonl
```

The broken plate and the working one occupy identical space. Only the player’s collision bit changes. [Follow the actual investigation](docs/evidence/investigation.jsonl) from ordinary input through mask inspection, rewind, repair and two matching replays.

[Verification](docs/status.md) · [Platforms](docs/platforms.md) · [Blood policy](docs/blood-policy.md)
