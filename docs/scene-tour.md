# Scene guide

[Back to Rakt](../README.md) · [Interactive demos](https://rakt-engine.notakshayp554218.chatgpt.site/#demos) · [Development report](https://rakt-engine.notakshayp554218.chatgpt.site/progress/)

[![Last Light. Sunset over a rescue buoy and pine-covered coast](evidence/signal-0.png)](https://github.com/notakshayp/rakt/raw/main/docs/evidence/last-light.mp4)

**Last Light** · [Watch sunset with sound ↗](https://github.com/notakshayp/rakt/raw/main/docs/evidence/last-light.mp4) · [Watch night with sound ↗](https://github.com/notakshayp/rakt/raw/main/docs/evidence/last-light-night.mp4) · [Reproduce the benchmark](last-light.md)

Steer through the swells toward the red light. When the buoy comes within six metres, press **Space**. Listen for the radio reply and watch the light change on the water.

[![A lighthouse beam sweeps through the mist above moonlit water](evidence/signal-night-0.png)](https://github.com/notakshayp/rakt/raw/main/docs/evidence/last-light-night.mp4)

## Try it

On Apple Silicon, install [Anomaly Blood 0.0.19](https://github.com/anomalyco/blood/releases/tag/v0.0.19) with its standard library and Xcode Command Line Tools. Then run the following commands.

```sh
git clone https://github.com/notakshayp/rakt.git
cd rakt
blood test
blood build -o rakt
./rakt play
```

On Windows x64, follow the [Windows setup](windows.md#what-you-need) once. Then run these in PowerShell.

```powershell
git clone https://github.com/notakshayp/rakt.git C:\src\rakt
cd C:\src\rakt
blood test
blood build -o rakt.exe
.\rakt.exe play
```

| Action | Controls |
| --- | --- |
| Look around independently of the boat | **Left-drag** or **arrow keys** · **C** faces forward |
| Switch between sunset and night | **N** |
| Accelerate or reverse · steer left or right | **W / S** · **A / D** |
| Confirm rescue when prompted in the title bar | **Space** |
| Start again · quit | **R** · **Esc** |

Last Light needs Metal on a Mac or Direct3D 12 on Windows. For a CPU scene, run `./rakt play bell --cpu`, or `.\rakt.exe play bell` on Windows. On Linux x86-64 build with `blood build rakt.headless -o rakt` and use the headless commands below.

## What the engine renders

| Distress signal | Rescue confirmed |
| --- | --- |
| ![Red lamp above the breaking swell](evidence/signal-off-390.png) | ![Green reply reflected in the same wave](evidence/signal-390.png) |

Both images use the same camera and wave phase at 6.5 seconds. Only the rescue flag changes. Four waves drive the buoy's height and tilt. Foam gathers at its base and breaks up across crests. At night the lighthouse sweeps a finite beam through the mist.

![The near shoreline, pine branches and rock at the waterline](evidence/signal-shore.png)

The coastline, sky and sea come from a procedural shader, written for [Metal](../games/signal/signal.metal) and [Direct3D 12](../games/signal/signal.hlsl). Fine water detail fades with distance. The scene uses no imported texture sets. Skinned characters and refractive caustics remain open. [See the measurements and limits](last-light.md).

## Alpine Pass

[![A flight over the river, through conifers toward snowy ridges](evidence/alpine-adaptive.png)](benchmarks.md#alpine-pass)

Fly through 22,074 trees, 2,442 rocks and 256 terrain chunks. Press **L** to compare full and adaptive mesh detail at the same resolution. The GPU keeps the vertex table while the engine updates which triangles to draw.

**[See all benchmark results](benchmarks.md)** · [Play Alpine Pass](benchmarks.md#play-the-standalone-example) · [Compare the full-detail frame](evidence/alpine-full.png)

Run `blood run rakt.bench` from the repository root for portable checks, `blood run rakt.bench -- --metal` for the full suite in a Mac desktop session or `blood run rakt.bench -- --windows` on a [Windows desktop](windows.md#check-it). All write `out/benchmarks/report.md` and `report.json`. GitHub Actions shows portable results in the run summary.

## Inspect a run

```sh
./rakt scenario run signal --json
./rakt mcp --project .
```

Call `signal_inspect` with `{}` to reproduce the [six checkpoints](evidence/signal-route.json) without a GPU. This read-only route uses the same steering and throttle as the videos. For interactive MCP control, pixel picking, rewind and replay, use **The Fourth Bell**. [See the 40 calls that diagnosed a stuck gate](evidence/lookout.jsonl).

## More 3D scenes

| Feature | Try it | Evidence |
| --- | --- | --- |
| Wet stone, shadows, reflections and distance-based sound | `./rakt play bell` · W/S walk, A/D turn, Space rings the bell | [Courtyard walk with audio](https://github.com/notakshayp/rakt/raw/main/docs/evidence/metal.mp4) · [Live timing](platforms.md#courtyard-frame-pacing) |
| CPU and Metal, detail and depth of field | In the courtyard press **H** for detail, **F** for a still and, on a Mac, **M** for backend | [Lens comparison](evidence/lens.html) · [Five inspection views](regression-gallery.md) |
| An independent game with its own mesh, camera and shader | [Check assets](metal-consumer.md#check-assets-before-opening-metal) · [Build Prism](metal-consumer.md) | [Orbit clip](https://github.com/notakshayp/rakt/raw/main/docs/evidence/orbit.mp4) · [GPU check](evidence/prism.json) |

Every screenshot above comes from the engine. Open the [capture gallery](evidence/index.html) locally for video playback and comparisons.

The [regression gallery](regression-gallery.md) covers collision, sound, replay and takeover. Its [concept image](regression-gallery.md#art-direction) is an art reference and is excluded from benchmark results.

[Architecture](architecture.md) · [Platforms](platforms.md) · [Blood policy](blood-policy.md) · [Contributing](../CONTRIBUTING.md) · [Roadmap](../ROADMAP.md) · [Notices](../THIRD_PARTY_NOTICES.md)
