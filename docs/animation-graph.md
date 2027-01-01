# Animation graphs

[Module](../engine/motion_chart.blood) · [Tests](../engine/motion_chart_tests.blood) · [Route data](../examples/consumer/prism/stride.json) · [Game](../examples/consumer/prism/stride.blood) · [Courier film](motion.md)

A chart tells a character which clips to play, how to mix them and when to switch. The game sets numbers such as speed and reads movement, markers and state changes. The route, transitions and layers are versioned data.

![Ten stages of the route, the effect of losing step marks and a crowd of 200](evidence/animation-graph.png)

The top row follows the route from standing to a sidestep. The middle rows show the same blend between a walk and a run every three ticks. The red figures keep both clips in step by foot marks. The grey figures lose the stride when the opposing legs cancel. The bottom row shows 200 characters at different places in the route.

## Run it

Follow the [SDK export](motion.md#reproduce) through `cd "$root"`. In the separate consumer package run the following with Blood 0.0.19.

```sh
blood build stridecheck.main -o stride-demo --release
./stride-demo --proof
./stride-demo --trace
./stride-demo
blood build prism.courier -o courier --release
./courier prism/courier.json
```

The first command after the build checks replay without timing anything. The next writes three pictures and two 900-line recordings in `prism-results/stride/`. Running it without arguments times four crowd configurations and two aligned controls. The last two commands build and time the separate courier. Run one timed scene at a time. The [shared suite](benchmarks.md) runs the release example and exports `stride-trace.jsonl` and `stride-rules.jsonl`.

The [older Prism courier](motion.md) uses its own [chart](../examples/consumer/prism/courier-plan.json). Its independent control replays the original player for comparison. The delayed sprint control changes one transition in the data and the first difference appears at tick 13.

## Use a chart

```blood
let .Ok(clips) = rakt.motion.compile(library,rig,1.0) else { return }
let .Ok(c) = rakt.motion.chart(move clips,plan) else { return }
let speed = rakt.motion.dial(c,"speed") ?? return
let a = rakt.motion.actor(c)
let news = rakt.motion.news_for(c)
// Repeat these two calls for each tick.
if !rakt.motion.set(mut a,speed,1.5) { return }
if !rakt.motion.step(c,mut a,.{},mut news) { return }
```

Characters share one chart. Each needs its own actor and event buffer. `news_for` reserves room for the maximum number of markers and changes before play. `news()` reserves 16 of each and works for small charts. A short buffer, mismatched actor, invalid pose or invalid cadence causes `step` to return false before advancing. Use `actor_bytes` and `news_bytes` to count the storage, including unused capacity. The resulting `a.pose` works with [skinning and contacts](motion.md).

A plan has `version: 1`, named `dials`, named `nodes` and a `first` node. The loader checks the rig, tracks, node references, dial names, state rules, clip markers, joint masks and expanded size. It rejects cycles, unused nodes and invalid numbers. The error identifies the failing part, for example `source`, `mask`, `steps` or `events`.

Compile again after changing the rig hierarchy. The loader checks each parent role against the compiled rig and returns `source` if one changed.

| Kind | Behavior |
| --- | --- |
| `clips` | Up to 16 locations on a line or a plane. Dials `x` and `y` choose the mix. At a location its clip plays alone. On a line the two adjacent clips blend linearly. |
| `layer` | Play `over` on top of `base` for each joint in `mask`. Multiply joint weights by `weight_by`. With `adds`, apply the difference from the first frame of clip `zero` or from the rig at rest. |
| `states` | Start in the first state. Each active machine takes at most one transition per tick, using the first matching rule in declaration order. Its children can be machines themselves. |

- All clips in a blend with `steps` need the same marker codes in the same order. A loop may start on either foot. A rule with `step` enters the next state at the same part of its stride.
- Rules can test dials with `above`, `below`, `least`, `most`, `equal` or `other`. Use `done` to wait until a clip ends or `after` to require time in the state. A `once` dial resets to zero when a rule testing it fires.
- A fading source continues to move without sending markers or taking decisions. An interrupted fade starts from the last displayed pose. `wait` defers the rule until the fade ends. A `pose_only` fade holds the source rotations and gives the incoming clip full movement immediately.
- Entering a nested machine starts a fresh visit. If its first rule takes a pose-only fade before the machine has displayed a frame, the source is the rest pose. Later interruptions in that visit still use the last pose displayed by that machine.
- `Detail.cadence` sets the interval between base pose evaluations from 1 to 16 ticks. Entry, state changes, markers and the end of a non-looping clip force an update. Set `layers` to false for distant characters. A `live` outermost layer can keep updating on a held base pose when layers are enabled.
- `playhead` returns the leading base clip, frame and completion flag after stepping. It allocates no trace. The first declared clip wins a tie.

## Inspect a tick

To check re-entry, run `blood test -k "a nested pose fade"`. The fixture raises
an arm for six ticks and then walks with the arm down for six. Each time the
gesture starts, the four-tick fade should lift the arm by 8.30° on its first
tick. Keeping the previous visit's raised arm made the second lift start at
51.34°. The test checks three visits each at cadences of 1, 4 and 16 ticks.

`news.changes` contains the source state, destination, rule and interruption flag. `news.heard` contains the ordered marker codes. The same node can occur in several places with independent clocks. The `place` field distinguishes those instances.

For a viewer, call `view(c,a)` outside the timed loop. Its `states` include the fade fraction and frozen source flag. Its `loads` give the playing clips, frames and positive weights. Its `mask` reports the weight applied to each selected joint at each layer. These are current target weights even when a distant actor displays an older pose. `node_name` and `state_name` resolve the plan indices.

Each line of `trace.jsonl` records one tick starting from zero, input, pose, jump height, view, changes and heard markers. The solo example repeats the route and compares every byte. The suite checks the digest, tick sequence and weights. It decodes each rule decision and matches it to the incoming state at that place. It checks all 48 marker ticks, codes and locations, including takeoff at 382 and touchdown at 423.

### Inspect rejected rules without allocating

Create one `trace_for` buffer and one `view_for` buffer before stepping.

```blood
let news = rakt.motion.trace_for(c)
let v = rakt.motion.view_for(c)
// Repeat after setting the dials.
if !rakt.motion.step(c,mut a,.{},mut news) { return }
if !rakt.motion.view_into(c,a,mut v) { return }
```

`news.decisions` follows the evaluation order. A live machine stops at the first selected rule. `Source` means the current state excluded the rule. `Early` and `Fading` explain waits. `Dial` gives the index of the first failed condition and the value it read. `Playing` means the clip had not ended. `Selected` corresponds to a change. A fading source does not evaluate rules. Each visit has its own place, even if two places use one machine.

`view_into` fills the target clip loads, masks and state weights. It refuses a short buffer before writing. The buffers belong to the viewer and can be reused each tick. Serializing a permanent record still takes memory. Use `news_for` to leave decision logging off for ordinary actors.

`rules.jsonl` and `trace.jsonl` join by tick. In the separate consumer inspect the transition after the jump.

```sh
./stride-demo --trace
jq 'select(.tick == 394) | .decisions' prism-results/stride/rules.jsonl
```

The legs skip rule 0 because the character is rising. Rule 1 reads ground as zero. Rule 2 wins because the rise clip ended. At tick 428 the landing and the nested walk each take one rule. The benchmark checks all 7,091 attempts including 1,737 failed dial tests and seven winners. The demo compares both streams byte for byte on replay and checks for allocations during each step and viewer update.

### Spread distant poses over time

Use `Detail {cadence:4,phase:actor_index%4,layers:false}` for a stable index independent of the worker assigned this tick. The actor samples a pose when its completed tick count modulo cadence equals phase. Phase defaults to zero and must be smaller than cadence. First frames, state changes, markers and clip endings still force an update. Changing phase or cadence immediately refreshes the pose. Disabling a layer baked into a held pose removes it on that tick, and restoring it also refreshes the pose. A live outer layer over a bare held walk can be changed without resampling the walk.

`scheduled_peak` is the most scheduled samples in any tick. `peak_updates` includes forced evaluations and excludes the initial pose on spawning. The 200-character replay schedules 50 per tick instead of 200 every fourth tick. The peak including forced work is 138 at tick 3, when many actors reach the same foot mark. Over 900 ticks the staggered actors evaluate 54,401 poses against 53,136 in the aligned control and 180,000 nearby. Some staggered evaluations no longer coincide with a marker, so spreading the work can increase the total.

## Measured

Linux x86-64, 900 ticks at 60 Hz, 15 joints, 10 clips, 11 nodes. The release replay compares 200 characters over all 900 ticks.

| Check | Result |
| --- | ---: |
| State changes at the expected tick | 7 of 7 |
| Steps, consecutive strikes of the same foot | 46, 0 |
| Largest turn of a leg joint in one tick, with and without fades | 0.50, 1.53 rad |
| Minimum peak foot separation, with and without step marks | 0.813, 0.562 m |
| Reserved per character, including events and game fields | 5,376 bytes |
| With optional rule logging, excluding the viewer buffer | 6,096 bytes |
| Matched character ticks | 180,000 |
| Exact comparisons across lane counts and detail settings | 540,000 |

The foot separation check measures how far the legs open during the transition
from walking to running. At each tick from 200 through 369 it takes the absolute
difference between the two ankle positions along the forward axis. It records
the largest separation in each of five 34-tick windows and reports the smallest
of those five peaks as `foot_span_m`. The same route without step marks gives
`foot_span_without_marks_m`. This measures leg motion within a frame. Measuring
stride length would require the distance between successive strikes of one foot.

The [replay](../examples/consumer/prism/stride_replay.blood) runs separately from timing. It compares every retained pose buffer and gameplay field between one and four lanes at each detail setting. Across detail settings it compares gameplay, including clocks, weights, state changes and markers. A temporary dial edit at tick 450 must be detected even though the displayed pose is unchanged.

Each clip clock carries rounding error into the next tick. Only clip nodes need these clocks, so the example uses 24 extra bytes per character. The native tests compare a blend against the integer frame number on all 100,000 ticks and check a marker on frame 257 after 256 one-frame steps. When playback speed changes just before a step, the rounded clock can read the next step while its carried fraction is still negative. The player uses both parts to choose the interval and decide when to wrap or finish. A regression at frame 22,048 checks that all 2,050 markers are delivered through the last frame. Run `blood test --engine native --release -k "rakt.motion"` in the engine package.

With compensated clocks, the Linux release export reproduced all 900 rows byte for byte on replay.
The trace's BLAKE3 digest was `bacd9b29906bed96718f1eead698ded6208da30a1b1985fa248a20f4c79408af`.
Compared with the original route, the walk now reports frame 36 at the end of the loop on ticks 95, 131 and 167. It previously rounded past the end to frame 0. All markers, decisions, weights and three pictures were unchanged.

The trace check caught all four edits tested separately. Two changed the takeoff
code and the rule for leaving the landing. The others replaced a decision or the
touchdown record with an empty object.

The [loader tests](../engine/motion_chart_tests.blood) compare the first matching
rotation of a loop against an exhaustive search on 5,460 pairs of marker sequences.
Using one two-clip node as both base and overlay reduces twelve stored boundaries to
six, while each occurrence keeps its own clock. The size tests accept 262,144
boundaries and reject 262,208.

The targets for 200 characters are p95 at or below 1.0 ms on one lane and 0.4 ms on four. The report gives the nearest-rank p50 and p95 in nanoseconds, budget status, allocation count and maximum number of distinct worker threads observed in a tick. A requested lane count does not guarantee that many physical cores. Timing is an observation. The suite requires truthful budget status and zero allocations in each measured loop.

### Staggered CPU timings

The Air-class targets are 1,000,000 ns on one lane and 400,000 ns on four for 200 actors. The table gives medians of nine release runs each, alternating the order of `c722ce3` and the changed game on Linux x86-64, AMD EPYC 7763, four CPUs available to the process. All nine runs met each p95 target with zero measured allocations on the caller and in the lane bodies. These are CPU update measurements. A physical MacBook Air run is still needed.

| Detail | Workers | Earlier p95 ns | New p95 ns | New p50 ns |
| --- | ---: | ---: | ---: | ---: |
| Near | 1 | 423,851 | 355,694 | 271,156 |
| Near | 4 | 215,212 | 216,063 | 146,343 |
| Far | 1 | 248,684 | 188,161 | 132,548 |
| Far | 4 | 152,585 | 138,909 | 88,125 |

With phase zero on the same new build the far p95 values were 256,238 and 151,793 ns. Median far ticks cost less when aligned, at 109,914 and 81,131 ns. Staggering spreads the peak while keeping marker work on the required tick. The original pose trace and all three images matched byte for byte.

### Isolated CPU timings

The target machine is a MacBook Air. These earlier aligned observations used a Linux x86-64 AMD EPYC 9V45 VM with 16 GiB of memory and a quota of four CPUs, on revision `d9f1cc1`. Run `./stride-demo` and `./courier prism/courier.json` separately in the exported game.

| Detail, 200 characters | Actual workers | p50 | p95 | p95 budget | Allocations |
| --- | ---: | ---: | ---: | ---: | ---: |
| Near | 1 | 145,551 ns | 219,553 ns | 1,000,000 ns | 0 |
| Near | 4 | 85,109 ns | 120,863 ns | 400,000 ns | 0 |
| Far | 1 | 61,223 ns | 155,746 ns | 1,000,000 ns | 0 |
| Far | 4 | 48,924 ns | 122,526 ns | 400,000 ns | 0 |

Game state agreed across all four configurations. The lower median for distant actors did not translate into a lower p95 on four workers in this run. The separate courier test includes contact solving and skinning.

| Couriers | p50 | p95 | p99 |
| --- | ---: | ---: | ---: |
| 1 | 11,047 ns | 12,259 ns | 68,945 ns |
| 32 | 363,982 ns | 570,395 ns | 1,201,562 ns |
| 256 | 3,145,410 ns | 3,850,169 ns | 4,695,911 ns |

The largest measured grip, slide, foot or penetration error across these runs was below 5 × 10⁻¹⁴ m.

## Limits

- MacBook Air timings remain open. Crowd timings cover the chart and game update. Skinning, rendering, viewer traces and replay comparisons run separately.
- The distant case updates the base every fourth tick and disables layers. The aligned controls share phase zero. All cases still advance clocks, root motion and events.
- A blend emits the markers of the clip with the most weight. Other markers outside the synchronized set can be missed when the lead changes.
- Height belongs to the game. The example uses a marker for takeoff and advances the jump itself.
- Saving and restoring a running actor is outside this interface. Clips turn local joints without scaling or translating them.
- A plan is limited to 1 MiB, 256 nodes, 1,024 expanded places, 64 dials and 16 levels below the root. Each machine allows 64 states and 256 rules. The event reservation must fit 65,536 markers.
- Each authored node stores step boundaries once per distinct clip, even at multiple dial positions. Repeated places keep separate clocks and blend weights. The chart allows 262,144 boundary values in total, or 2 MiB of double-precision payload. A larger schedule fails with `bounds`.
- Root keys must fit single precision. The chart reserves room for a whole tick of movement, including turns and loop crossings. Its margin is 64 times the largest sum of absolute coordinate changes from a clip's starting position. A margin beyond the single-precision range returns `motion` at load time. Rebase an actor whose position leaves less than that margin before calling `step`.
