# Animation graphs

[Module](../engine/motion_chart.blood) · [Tests](../engine/motion_chart_tests.blood) · [Example data](../examples/consumer/prism/stride.json) · [Example game](../examples/consumer/prism/stride.blood)

A chart decides what a character plays: clips that blend by numbers, layers for parts of the body, and states with rules, inside one another. It is data. The game sets dials such as speed, and reads markers, state changes and the way of the root.

![Ten moments of a route from standing to a sidestep, a walk with and without step marks, and 200 characters](evidence/animation-graph.png)

Above: one route from standing over walking, running, a jump and landing to aiming and sidesteps. Middle: halfway between walking and running, three ticks apart. The red row keeps its clips in step by foot marks. The grey row does not, so the legs of both clips cancel out. Below: 200 characters at different places of the route.

## Run it

Export the SDK as for the [courier](motion.md#reproduce), then run `blood run stridecheck.main --release` in `examples/consumer`. It prints every state change with its tick and writes three pictures to `prism-results/stride`.

## Use it

```blood
let .Ok(clips) = rakt.motion.compile(library,rig,1.0) else { return }
let c = match rakt.motion.chart(move clips,plan) { .Ok(c) => move c, .Err(why) => { return } }
let speed = rakt.motion.dial(c,"speed") ?? return
let a = rakt.motion.actor(c)
let news = rakt.motion.news()
// Each game tick:
let _ = rakt.motion.set(mut a,speed,1.5)
let ok = rakt.motion.step(c,mut a,.{},mut news)
```

`a.pose` works with everything in [skeletal animation](motion.md). All characters share one chart. `chart` refuses a wrong plan with one word: size, plan, version, dial, node, rule, first, depth, clips, spot, clip, steps, base, over, mask, state or kind.

| Kind | What it does |
| --- | --- |
| `clips` | Up to 16 clips at places on a line or a plane, blended by the dials `x` and `y`. At its own place a clip plays alone. Beyond the outermost ones the nearest plays. |
| `layer` | Plays `over` on top of `base` for the joints in `mask`. With `adds` it adds the difference between `over` and the first frame of the clip `zero`, or the rig at rest. |
| `states` | One state at a time, the first one first. The first rule in the list that holds fires, at most one in a tick. |

- **In step.** Clips with `steps` are stretched so that their marks fall together. All must have the same marks in the same order. A clip that loops may begin on either foot. Without `steps` they go by their length. A rule with `step` begins the next state in the same step.
- **Rules** test dials (`above`, `below`, `least`, `most`, `equal`, `other`), wait for the end of a clip with `done`, or for ticks with `after`. A `once` dial goes back to zero when a rule that tests it fires. While a state fades out it goes on, but takes no decisions and is not heard.
- **Cut short.** When a fade is interrupted, the next one begins from the pose that was shown last. `wait` lets a rule wait instead.
- **Reuse.** A node may be used in many places. Each has its own clocks and states.
- **Far away.** `Detail` holds the pose for up to 16 ticks and leaves out layers. States, markers and the root are the same for every detail, to the bit.
- **Trace.** `news.changes` tells node, states and rule of every change. `view` lists each clip with its frame and weight and where every machine stands.

## Measured

Linux x86-64, one route of 900 ticks at 60 Hz, 15 joints, 10 clips, 12 nodes. The budget for 200 characters is 1 ms a tick on one core and 0.4 ms on four.

| | Result |
| --- | ---: |
| State changes at the expected tick | 7 of 7 |
| Steps, and those where the same foot came twice | 46, 0 |
| Largest turn of a leg joint in one tick, and the same without fades | 0.50, 1.53 rad |
| Smallest stride from walk to run, and the same without step marks | 0.81, 0.56 m |
| Memory of one character | 4,744 bytes |
| Requests for memory in 900 ticks of 200 characters, on one core and on four | 0 |

| 200 characters, one tick, four quiet runs | Half of the ticks take at most | 95% take at most |
| --- | ---: | ---: |
| One core | 0.18 ms | 0.20 to 0.21 ms |
| Four cores | 0.09 to 0.10 ms | 0.12 to 0.14 ms |
| Far away: a pose every fourth tick, no layers, one core | 0.06 ms | 0.14 to 0.15 ms |
| Far away, four cores | 0.05 to 0.06 ms | 0.09 to 0.10 ms |

A chart of one clip gives the same root, markers and pose as `rakt.motion.advance`, to the bit.

## Limits

- Not measured on a Mac. Times are for the chart alone, without skinning and drawing.
- Four cores halve the time for 200 near characters and hardly help far ones: sharing out so little work costs as much as it saves.
- Far characters all pose in the same tick here. A game can spread them out by starting them at different ticks.
- A blend of clips hears the markers of the one with the most weight. Marks in `steps` are never lost. Others can be missed when the lead changes between them.
- Height belongs to the game. The example owns the jump and only asks the chart when to take off.
- A character cannot be stored and loaded yet. Clips move joints by turning them, not by scale or place.
- At most 256 nodes, 1,024 places, 64 dials, 64 states and 256 rules for each machine, and 16 levels.
