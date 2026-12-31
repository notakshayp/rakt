<p align="center">
  <a href="https://rakt-engine.notakshayp554218.chatgpt.site/"><img src="brand/rakt.svg" alt="Rakt Engine. Written in Blood." width="370"></a>
</p>

# Rakt Engine

Rakt is an open-source 3D game engine written in [Blood](https://github.com/anomalyco/blood). Players and agents share the same controls. Record a run, rewind to a decision and replay it to verify a fix.

**[Watch the showreel](https://rakt-engine.notakshayp554218.chatgpt.site/)** · [Demos](https://rakt-engine.notakshayp554218.chatgpt.site/#demos) · [Capabilities](https://rakt-engine.notakshayp554218.chatgpt.site/#engine) · [Engine status](https://rakt-engine.notakshayp554218.chatgpt.site/progress/) · [MIT](LICENSE)

[![Last Light, a rescue buoy and a lighthouse at sunset](docs/evidence/signal-0.png)](https://github.com/notakshayp/rakt/raw/main/docs/evidence/last-light.mp4)

**Last Light** · [Sunset with sound](https://github.com/notakshayp/rakt/raw/main/docs/evidence/last-light.mp4) · [Night with sound](https://github.com/notakshayp/rakt/raw/main/docs/evidence/last-light-night.mp4)

**Pre-alpha.** Last Light runs on Metal on Apple Silicon and on [Direct3D 12 on Windows x64](docs/windows.md). The CPU games, replay viewer and visible agent sessions open native windows on both. Linux x86-64 supports headless replay and [Vulkan checks](docs/linux-vulkan.md). The [report](https://rakt-engine.notakshayp554218.chatgpt.site/progress/) labels hardware captures, offline renders and work still in testing.

## Try it

Install [Blood 0.0.19](https://github.com/anomalyco/blood/releases/tag/v0.0.19) with its standard library. On a Mac, install Xcode Command Line Tools. On Windows, [build the compiler from source](docs/windows.md#build-blood-0019) first. That release has no Windows archive.

```sh
git clone https://github.com/notakshayp/rakt.git
cd rakt
blood test
```

| Platform | Build | Run |
| --- | --- | --- |
| Apple Silicon | `blood build -o rakt` | `./rakt play` |
| Linux x86-64 | `blood build rakt.run.headless.main -o rakt` | `./rakt scenario run signal --json` |
| Windows x64 | `blood build -o rakt.exe` | `.\rakt.exe play` |

In Last Light, steer with **WASD**. Press **Space** within six metres of the buoy and watch the red light turn green. **N** switches between sunset and night.

On a Mac or Windows, also try the following. In PowerShell write `.\rakt.exe` for `./rakt`.

```sh
./rakt play bell                    # walk through a courtyard
./rakt watch fixtures/ember.rkt     # step through a recording and take over
./rakt mcp --project . --visible    # show an agent's game in a window
```

The last command waits for an [MCP client](docs/agent.md). On Windows, `blood run rakt.run.windows.main` packages [Last Light as a separate player](docs/windows.md#build-and-play-last-light).

[Scene guide](docs/scene-tour.md) · [Build a game](docs/metal-consumer.md) · [Windows](docs/windows.md) · [Agent controls](docs/agent.md) · [Benchmarks](docs/benchmarks.md) · [Roadmap](ROADMAP.md) · [Contributing](CONTRIBUTING.md) · [Notices](THIRD_PARTY_NOTICES.md)
