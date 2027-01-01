# Machine budgets

A fanless MacBook Air and a desktop should run the same game. [`rakt.afford`](../engine/afford.blood) picks how much of each picture feature a machine can afford, and keeps picking as the machine warms up.

1. List your `Feature`s. Each offers steps from least to most, with their cost on a reference machine and a `worth` that you judge by eye.
2. Describe the machine as a `Class`: its frame rate, and what pictures may take of processor time, graphics time and memory.
3. `plan` starts with the best steps that fit. It refuses a class that cannot even hold the least steps.
4. After each frame, call `observe` with the measured times. It moves at most one feature by one step and says why.
5. Read `amount` for each feature and pass it on, for example as the budget of `rakt.bounce.update`.

```blood
let change = rakt.afford.observe(mut plan,cpu_us,gpu_us)
let probes = rakt.afford.amount(plan,"light probes") ?? 48.0
```

The plan learns how much slower or faster than the reference this machine is. Three late frames in a row lower the step that saves most for what it takes away. One late frame changes nothing. Each change holds for the next 20 observations. A step up needs four seconds of known headroom and must fit into 85% of the budget. When a step up has to be taken back within ten seconds, the next one waits twice as long. An unknown graphics time never raises anything.

[`rakt.quality`](../engine/quality.blood) stays the simple choice for a game with one ladder for the graphics side and one for the processor. Use one of the two, not both.

**Never let a rule of the game depend on a step.** The check below compares the state of a real physics scene on all four machines.

## Check it

```sh
blood run thriftcheck.main --release
```

![Frame times of four modelled machines over five minutes](evidence/machine-budgets.png)

Top: fanless Air and larger Mac. Bottom: desktop and phone. Red keeps the first choice, yellow follows the machine, white is the limit. The blue band shows how much of the picture is on.

| Modelled machine | Late, fixed | Late, managed | p95, fixed | p95, managed | Worth at the start | Worth at the end | Changes |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Fanless Air, 30 Hz | 7,391 | 0 of 9,000 | 42.6 ms | 25.7 ms | 17.8 | 14.3 | 8 |
| Larger Mac, 60 Hz | 0 | 20 of 18,000 | 9.7 ms | 13.6 ms | 14.0 | 18.3 | 14 |
| Desktop, 60 Hz | 0 | 0 of 18,000 | 8.4 ms | 12.1 ms | 13.6 | 19.2 | 10 |
| Phone, 30 Hz | 8,836 | 1 of 9,000 | 59.0 ms | 21.9 ms | 16.4 | 6.6 | 13 |

The best possible worth is 19.2. No change was taken back within ten seconds on any machine. The game state was the same on all four. The [original check](https://github.com/notakshayp/rakt/commit/bb7b7a52421f6c493b39c0e99f6875f61c1d4e22) reported under 0.1 µs per decision. The shared suite checks each game state directly, including all four digests, and rejects missing counters.

## Read a machine's costs

The **Machine budgets** row in [the shared report](benchmarks.md) lists all nine choices in each machine's `ledger` after the last decision. Each entry gives the selected amount, processor and graphics time in microseconds on the reference machine, and bytes. `total` comes from `rakt.afford.cost`. The check subtracts every entry independently and requires an exact zero remainder in all three columns. It also compares each named amount with the values supplied to the game.

| Model | CPU allowance | Graphics allowance | Memory allowance |
| --- | ---: | ---: | ---: |
| Fanless Air | 9,000 µs | 26,000 µs | 600,000,000 B |
| Larger Mac | 6,000 µs | 14,000 µs | 1,500,000,000 B |
| Desktop | 6,500 µs | 14,500 µs | 3,000,000,000 B |
| Phone | 7,000 µs | 22,000 µs | 300,000,000 B |

Keep processor and graphics totals separate. Their work overlaps. When deciding whether to move up, subtract the cost of the current setting and add the cost of the proposed one. For example, moving from four to eight contact steps adds 800 µs of reference graphics time with no extra processor time or bytes. The controller scales both time totals by the pace it learned from observations before applying its 85% rule. A faster machine can therefore carry a larger reference total. Bytes always have to fit. `peak_bytes` covers the entire ride, while `total.bytes` covers the final selection.

| Final choices, Linux x86-64 replay | Reference CPU | Reference graphics | Final bytes | Peak bytes | Last minute p95 |
| --- | ---: | ---: | ---: | ---: | ---: |
| Fanless Air | 2,960 µs | 14,750 µs | 218,000,000 | 286,000,000 | 23.85 ms |
| Larger Mac | 4,650 µs | 27,100 µs | 318,000,000 | 320,000,000 | 13.51 ms |
| Desktop | 7,100 µs | 31,400 µs | 440,000,000 | 440,000,000 | 12.16 ms |
| Phone | 2,140 µs | 6,850 µs | 156,000,000 | 248,000,000 | 21.49 ms |

All 36 entries matched. All earlier fields in the four machine rows agreed with 508b6f1, as did the chart PNG byte for byte. Every class produced the same game digest, `a22836fe3e7dd698afa56adbd265daae7e6845504f1d6f59036dd2c53198e292`.

## Equal cost steps

Contact shadows in the [game profile](../examples/consumer/prism/thrift.blood) take 50 µs of modelled CPU time at either four or eight search steps. Turning the effect off removes that cost. Looking only at the next lower step used to report a floor while this saving was still available.

For each feature, `observe` now looks down to the nearest saving on the late side and charges the full loss of worth to reach it. That is 50 µs for 1.2 worth in this example. The controller moves just one step. If pressure clears at four, it can stop there. If both CPU and graphics have been late for three observations, the larger relative overrun comes first. When that side has no saving left, the controller can still reduce the other one. It reports the side that caused the actual change. Comparing whole multiples of each budget before the remainders keeps even the largest unsigned readings safe.

In the [exported consumer](entities.md#play-and-inspect), use Blood 0.0.19 and run

```sh
blood run thriftcheck.main --release -- --pressure
blood run thriftcheck.main --release -- --still
blood run thriftcheck.main --release -- --frame 96
```

The [replay](../examples/consumer/thriftcheck/pressure.blood) warms up for 300 ticks and then checks all 360 ticks of a 30 Hz model. The grove costs 6,000 µs of CPU time before contacts. Ticks 30 through 89 add 2,975 µs each. The CPU budget is 9,000 µs. With contacts on, the load reaches 9,025 µs. Turning them off takes that to 8,975 µs. The control changes only the cost of the off step to 50 µs, so there is no possible CPU saving.

| Linux x86-64, supplied costs | [508b6f1](https://github.com/notakshayp/rakt/commit/508b6f114190bd19ac18ce08d1b1574b0c307955) | Updated | Flat control |
| --- | ---: | ---: | ---: |
| Ticks over the CPU budget | 60 | 24 | 60 |
| Ticks reporting a floor | 58 | 0 | 58 |
| Ticks with contacts off during load | 0 | 36 | 0 |
| Sum of selected steps across 360 ticks | 2,880 | 1,356 | 2,880 |
| Collision hits | 241 | 241 | 241 |

The decisions at the end of ticks 32, 53, 173 and 293 select four, zero, four and eight steps for the next tick. The first calm tick is 54, while the extra load is still present. The two 120-tick recovery periods prevent a rapid return to full cost. Both runs produced the same BLAKE3 digest of every [Valley](valley.md) ray result, including misses.

The old engine exits 1 on `--pressure`. To reproduce that result, copy the current `thriftcheck` package into a separate export of 508b6f1. Run `--frame 96` in each export to see which value each engine actually selects. The output goes in `prism-results/thrift`.

The old replay had 261 incorrect selections. The updated replay returned the following line and exited 0.

```json
{"ok":true,"model":true,"ticks":360,"wrong":0,"contacts":{"changes":[32,53,173,293],"next_steps":[4,0,4,8],"over":24,"at_floor":0,"saved":36,"hits":241,"samples":1356,"gameplay":"adb972a8ed507dd4a1cc885e386668293722fa2c90fa804995547c9f7b41d4e1"},"flat":{"changes":[],"next_steps":[],"over":60,"at_floor":58,"saved":0,"hits":241,"samples":2880,"gameplay":"adb972a8ed507dd4a1cc885e386668293722fa2c90fa804995547c9f7b41d4e1"}}
```

### A walk through the grove

| Eight steps at tick 120 | Zero steps at tick 120 |
| --- | --- |
| ![Sunlit grass and a mountain trail marker with contact shadows](evidence/budget-before.png) | ![The same shot with contact shadows off during recovery](evidence/budget-after.png) |

The [12-second walk](evidence/budget-grove.mp4) is an offline CPU render at 1280 × 720 and 24 frames per second. A separate camera moves through the Valley grove while the original ray query continues at 30 Hz. The [scene](../examples/consumer/thriftcheck/grove.blood) generates the trees, trail, flowers and marker in Blood from fixed integer indices. It uses no random input or external assets.

Frame 96 is four seconds in. The camera is at (−0.375, 1.1475, 0.62) metres, with yaw 0.12 and pitch −0.081 radians and an 840-pixel focal length at output size. Look at the grass beside the marker and under the fir branches. The still check compares the object and depth at every pixel and requires the sky to match.

The two independent `--frame 96` captures matched the corresponding `--still` PNGs byte for byte. Across 921,600 pixels, 801,947 changed in at least one channel and 442,190 changed by eight or more values in a channel. The mean absolute difference in encoded RGB was 0.02704 on a scale of zero to one. All object IDs, depth values and sky pixels agreed.

During playback the search drops from eight to four steps at frame 27 (1.13 s), switches off at frame 44 (1.83 s), then returns at frame 140 (5.83 s) and reaches eight steps at frame 236 (9.83 s). The lighter grass in the middle is the temporary loss of contact shading.

All 288 H.264 frames decoded and were distinct. The source for frame 96 matched the second PNG byte for byte. Compression softens fine foliage. The decoded frame scored 0.921461 on FFmpeg’s structural similarity comparison with that PNG converted to BT.709 YUV 4:2:0. Use the PNG pair for exact comparisons.

To recreate the film in the export, use the following commands. The frame range ends before 288. Each output frame samples tick `floor(frame × 30 / 24)`.

```sh
blood build thriftcheck.main --release -o valley
./valley --film 0 288
ffmpeg -framerate 24 -i prism-results/thrift/grove-%d.png -frames:v 288 -an \
  -vf 'scale=out_color_matrix=bt709,format=yuv420p' -color_primaries bt709 \
  -colorspace bt709 -color_trc bt709 -c:v libx264 -threads 1 -preset medium \
  -crf 20 -maxrate 5700k -bufsize 8600k -movflags +faststart -map_metadata -1 budget-grove.mp4
```

## Limits

- **These are modelled machines.** The reference costs, speeds and heat are assumptions, not measurements of an M5 or any other chip. [#76](https://github.com/notakshayp/rakt/issues/76) measures a real one. Then replace the reference costs.
- The plan controls amounts. Your game still has to apply them, and a change of the render scale needs a renderer that accepts it.
- Costs of features are added up. Features that share work cost less than that.
- The contact replay isolates a CPU budget. A tick over this budget can still meet the full frame deadline. Neither the replay nor the film measures live frame rate, thermals or GPU performance.
- The film runs the actual [horizon search](../engine/nearby.blood) at 320 × 180 with three directions, approximate surface normals and a 0.69 m radius. At zero steps it skips the search and its temporary buffers. The other effects are fixed for the comparison.

## Measure a machine

Start with a fanless M5 MacBook Air, then run the same committed tree on a larger Apple silicon Mac, a Windows x86-64 desktop and a Linux x86-64 desktop. Use the public inventory labels `air-m5`, `mac-large`, `windows-desktop` and `linux-desktop` respectively. Check the physical machine, power mode and foreground state before accepting a baseline. The collector records the platform, processor model, compiler, Git revision, first parent where available and route version. Leave personal names, serials and hostnames out of the label.

On the first station, with Blood 0.0.19 and a quiet foreground, run

```sh
blood run rakt.calibrate -- record air-m5
blood run rakt.calibrate -- plant air-m5
```

Each command prints a fresh receipt path under `out/calibration`. Keep the first stable ordinary receipt as the approved baseline. Collect another ordinary receipt at each subsequent revision. The second command adds seven actual sorts to the 64-lamp step. It is a control and can never approve a baseline. Feed the paths to the following commands in chronological order. Here `base.json`, `next.json` and `plant.json` stand for those saved files.

```sh
blood run rakt.calibrate -- history base.json plant.json
blood run rakt.calibrate -- history base.json next.json
blood run rakt.calibrate -- fleet air-base.json air-next.json mac-base.json mac-next.json win-base.json win-next.json linux-base.json linux-next.json
```

A control should return 1 and identify `lamps`, `64` and `cpu_ns`. Use the last command as the release gate. It requires all four roles, a changed revision, the same final commit across the fleet and no controls. It can read files copied from the four systems. It cannot verify who produced a file. Keep approved receipts with the corresponding commit artifacts.

The [collector](../bench/calibration.blood) exports the committed SDK and [Prism game](../examples/consumer/prism/calibration.blood), builds a release binary with full LTO, and claims a directory before timing. On macOS the claim is shared with the sustained presentation test. The claim is in the OS user temp directory on Mac and Windows and in `/tmp` on Linux. Use one account and one temp directory on each machine. Schedule other profilers, benchmarks and thermal tests separately. An interrupted claim needs operator inspection before reuse.

### What the CPU route measures

The `prism-cpu-2` route takes names, amounts and visual worth from the game. All CPU and byte costs come from fresh samples. The 30 Hz picture allowance is 28,000 µs and 600,000,000 bytes, leaving 5.33 ms per frame for other work. The CPU path issues no GPU work. The planner requires a positive GPU ceiling, so its unused allowance is 1 µs with zero charges. The public [calibration API](../engine/calibration.blood) also accepts paired GPU timings when a different protocol supplies them.

| Feature | Timed work |
| --- | --- |
| Render scale | Draw the lookout at five fractions of 160 × 90 |
| Light probes | Update 16, 48, 96 or 256 probes from an identical room and queue |
| Fog boxes across | Fill 24 slices at 32, 64 or 96 boxes across |
| Shadow tiles a frame | Redraw 2, 6 or 12 tiles in a fresh market atlas |
| Lamps | Sort 16, 64 or 256 market lights into boxes |
| Contact shadow steps | Off, or 4 or 8 search steps on an 80 × 45 view |
| Hair strands | Swing 100, 250 or 500 eight-point guides |
| Decals | Build the drawing order of 1,000, 4,000 or 10,000 marks |
| Moving faces | Pose and deform 4, 16 or 64 heads |

The collector rests 10 ms between settings, warms each active setting for four iterations and records nanoseconds. It checks the median absolute deviation at 9, 17, 25, 49 and 97 samples. Stop when that deviation is at most 10% of the median. Keep all samples and rest another 100 ms before each of the last two batches. After the whole route, rest 500 ms and repeat only settings still noisy after 97 samples. Allow two such rounds. Keep each superseded series in `capture.retries` and reject retries of stable or mismatched work. The off step must be empty. Charge the upper quartile rounded up to µs and the maximum of retained feature storage plus frame allocation traffic. This byte charge is a conservative working allowance. Shared input assets, driver storage and process RSS are outside it. Carry forward a lower step's larger charge within its ladder. The planned settings and the minimum settings must give identical physics digests over 90 ticks.

### Read the gate

Each machine keeps its own first stable plan. Reprice those same choices, even when an adaptive plan could hide a slowdown by dropping quality. Report a regression on any exceeded allowance, a CPU or GPU median increase of at least 15% and 2 µs with separated middle quartiles, or byte growth above both 15% and 4,096 bytes. The report keeps the first observed revision. Only a continuous first-parent series of conclusive runs supports an exact attribution. A later recovery can pass while the earlier incident remains in the report.

Gate on status 0 only. A regression returns 1. Missing evidence, an incompatible setup, changed game state or a noisy comparison returns 2. I/O or collection failure returns 3. Supply 2–256 distinct regular files up to 128 KiB each and up to 32 stations. Keep the compiler, system, processor and workload fixed within a series. A noisy run can still reveal a hard budget breach.

The [shared row](benchmarks.md) saves `machine-receipt.json` and times an independent planted sort. Its verdict covers the control on that host. The separate fleet row stays skipped until the operator supplies all four histories. These isolated CPU prices do not establish GPU frame time, foreground presentation or sustained thermals.

### Count independent observations

Each history, fleet and paired comparison accepts a capture only once.
The engine fingerprints the validated capture, including its station,
revision, game, raw samples and retries. Renaming a file, copying it,
adding JSON whitespace or reordering fields cannot supply another reading.
Reusing one AB pair five times or a single baseline ten times returns 2.
A separate run at the same revision can still count, even if its median
prices happen to match. Two readings identical down to every sample count
as one. This check detects accidental reuse. It cannot establish where a
recording came from.

### Confirm a slowdown on a busy host

A single comparison can flag unrelated steps if the processor clock
changes between builds. Run five pairs before attributing a slowdown to a
particular setting. Use the public inventory ID of the station you are on.
Both revisions must implement the same calibration route.

```sh
blood run rakt.calibrate -- pair linux-desktop HEAD
blood run rakt.calibrate -- pair linux-desktop plant
blood run rakt.calibrate -- pair linux-desktop HEAD^1
blood run rakt.calibrate -- replay path/to/pairs.json
```

The first command uses one binary for both sides. The second changes only
the work at 64 lamps and should return 1 with a repeated change at that
setting. The third compares the first parent with the current commit.
The collector builds each distinct revision once before taking the timing
lock. It runs the complete route ten times in AB, BA, AB, BA, AB order,
where A is the baseline and B is the candidate. All ten receipts go to
one fresh `pairs.json`. The collector prints its path on standard error.
Replay reads the file and recomputes the report without building or timing.

The report keeps a separate count for each setting and metric. A hit
requires the same thresholds as an ordinary comparison within that pair.
Four or five hits confirm a change in both orders. Two or three are
intermittent. One is isolated. The report includes these observations even
when the change does not repeat. A noisy timing removes that pair from
the affected clock comparison. The byte comparison still uses it.

The same first baseline plan is repriced ten times. A repeated change or
four candidate misses with a stable baseline and at most one baseline
miss returns 1. Intermittent changes, other budget misses, fewer than four
usable pairs, a noisy first baseline or an undetected plant prevent a
pass. A control can never approve a release. This test helps identify the
step to investigate. The stricter history and fleet gates still apply.

### Replay the Linux measurements

These [three recordings](evidence/calibration) contain the samples,
retries, measured prices and selected quality for 30 full routes on one
Linux x86-64 host. The workload ran on one logical processor of an
AMD EPYC 7763 with Blood 0.0.19, full LTO. Use the saved data to test
attribution independently of the speed of the computer doing the replay.

Run each command separately. The first returns 1 for a confirmed slowdown.
Both controls return 2 with a report because their results are inconclusive.
The replay recomputes the result from each recording.

```sh
blood run rakt.calibrate -- replay docs/evidence/calibration/lamps.json
blood run rakt.calibrate -- replay docs/evidence/calibration/same.json
blood run rakt.calibrate -- replay docs/evidence/calibration/parent.json
```

| Five pairs each | Repeated changes | Usable budget pairs | Baseline misses | Candidate misses |
| --- | --- | ---: | ---: | ---: |
| Eight sorts at 64 lamps | CPU and bytes at that setting | 4 | 0 | 1 |
| Same binary on both sides | None | 5 | 2 | 4 |
| First parent against candidate | None | 3 | 0 | 0 |

The plant and same-binary control used [8381d76](https://github.com/notakshayp/rakt/commit/8381d76c2d8857f9d5f84681c37afb0bc6667bb9).
The third recording compared [d3f24c2](https://github.com/notakshayp/rakt/commit/d3f24c23ef925c964b1fe5a1a9ef4ec78ca9262c)
to that revision. At 64 lamps the planted CPU median rose from 247,102 to
2,046,159 ns, and allocation traffic rose from 1,043,604 to 8,348,832 bytes.
Each signal appeared five times. Six other increases appeared once each.

The same-binary control missed the budget on both sides. The first parent
had fewer than four reliable pairs for one timing. Neither control supports
a regression claim or a release decision. These recordings test the
detector. The fleet gate still needs current results from the four stations.
