# The Last Crossing

The last ferry is holding off the landing in the rain. The night clerk has a service key and a dark pier. A player must find the circuit breaker and get back to the rail to signal the boat.

This first [#341](https://github.com/notakshayp/rakt/issues/341) check runs four scripted actions. The clock jumps to the next action. The ten minutes below describe the intended story, with no claim about play time or frame rate.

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

[Street setup](../examples/consumer/ferrycheck/street.blood) uses public editor commands to author two prefabs and place a service door and lamp. It reopens the editor log and builds a runtime world. Each input must be within one metre of its target. The test supplies positions directly. Movement between them, weather, live sound, spoken dialogue, settings and live rendering are still to come. The [service room](service-room.md) has pictures and a short clip with music.

[Checkpoint code](../examples/consumer/ferrycheck/checkpoint.blood) uses a memory filesystem with the engine's [save slots](saves.md). It stores the key and the two object values, then resolves their stable IDs in a new world. It rejects a stale write, missing object, prematurely lit lamp and different game content. The three rejected restores must leave the destination unchanged. This is a single checkpoint with no physical disk or process restart test.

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

The hardware target remains a 20-minute run on a physical MacBook Air, two consecutive loops at p95 ≤ 33.33 ms per frame and cold start ≤ 5 s. Record peak memory, hitches and thermal state. Weekly hardware checks and sessions with five first-time players remain open.
