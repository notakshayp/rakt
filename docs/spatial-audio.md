# Walk past a wall and through a cave

Prism plays the repository's existing [Ember pickup recording](evidence/ember.wav)
through the public [spatial mixer](../engine/spatial_mixer.blood).
The [route](../examples/consumer/prism/grotto_walk.blood) supplies its
motion and level geometry. Both the wall and the cave use the stone in
[the shared surface test](surfaces.md). Nothing in the playback path
depends on a render camera.

## Reproduce the comparison

Run `blood run rakt.bench` with Blood 0.0.19. Inspect **Spatial mixer** in
`out/benchmarks/report.json`. The [check](../bench/acoustics.blood)
also leaves `cave-walk.wav` beside the executable in the exported
consumer. To run the independent package directly, start at a committed
checkout and export a fresh copy.

```sh
stage=$(mktemp -d)
git archive HEAD examples/consumer | tar -xf - -C "$stage"
root="$stage/examples/consumer"
git archive HEAD LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal | tar -xf - -C "$root/kit"
cp docs/evidence/ember.wav "$root/source.wav"
cd "$root"
blood build prism.grotto_walk -o grotto
./grotto source.wav cave-walk.wav
```

Omit the second argument for JSON only. The command refuses an existing
destination. The file contains 68,400 stereo PCM16 frames at 24 kHz.
Open it in a stereo player to hear the walk. Physical device latency,
speaker response and headphones are outside the comparison.

## Read the route

The source stays behind the listener's nominal +Z view, at z = 0 while
the listener stays at z = 4. Both move horizontally. Each 60 Hz simulation
tick covers exactly 400 samples. The cue starts at sample 437, which is
tick 1 plus 37 samples. Direct sound arrives later. The radial velocity
changes consume the source by sample 60,366. The voice retires at
64,462 after retaining 4,096 frames for delayed returns. At each checkpoint
the JSON includes both poses and velocities, response paths and channel
RMS amplitudes over the current tick.

| Tick | Check |
| ---: | --- |
| 4 | The offscreen source is audible on the right. |
| 20 | One stone panel covers the line of sight. |
| 83 | The listener has entered the chamber's one-metre transition by 45 cm. |
| 100 | Both sides and the back of the cave contribute early reflections. |
| 117 | The room contribution falls to 45% near the exit. |
| 140 | The outdoor path is clear and the chamber contribution is zero. |

The streaming pass reads frames 8,000 through 67,999 from the file as
space becomes available in a 1,024-frame ring over 149 reads. It pulls 61, 127 and
212 frames per tick. The offline reference uses a single 60,000-frame
source read and one 400-frame pull per tick. Their WAV bytes, event logs
and path readings must match. Neither run may clip or starve.

`peak_buffer_bytes` counts allocated source rings, mono path histories,
headphone delay lines (512 bytes per queued voice when enabled) and the
stereo room history, in bytes. It excludes decoder scratch space,
metadata and the consumer's retained output. `rss_bytes` is the process
high-water mark at the end of each pass, so it can include earlier work.
`pull_p95_ns` measures all pulls and copying into the offline take for
one tick. Disk reads and final WAV encoding are outside that timer.

## Recorded comparison

[Linux x86-64 on 7a489f0](https://github.com/notakshayp/rakt/actions/runs/51530531712/job/159255530144)
matched all 68,400 frames, with no underruns. The stream's p95 pull
cost was 11,637 ns per 400 frames. Time varies with the host.

| Measurement | First condition | Second condition |
| --- | ---: | ---: |
| Allocated sample buffers, streamed and offline | 106,496 B | 578,304 B |
| Left-side source, left and right RMS | 0.013585 | 0.006792 |
| Occluded left RMS, dry and wet stone | 0.003348 | 0.000907 |
| Cue start and retirement, samples | 437 | 64,462 |

## Inspect response times

[Matched probes](../examples/consumer/prism/acoustic_probes.blood) use
only the first half-second pickup at source frames 8,000 through 19,999.
The impulse response is represented by delay taps and coefficients.
The probes locate the first differing samples of the same recording
with paths enabled or disabled. They subtract its measured onset and
the scheduled start. They add no test tones or impulse clips.

| Comparison | Expected first arrival at 24 kHz |
| --- | ---: |
| Four metres in air | 280 samples |
| Cave side reflection, path length √52 metres | 505 samples |
| Direct path and one 12-metre room return | 1,120 samples |

The reflected take uses finite panels without a room tail. Subtracting
that take from the complete cave take isolates the first late return.
Other probes check a mirrored pair with a 2:1 channel amplitude ratio,
half distance, a half-gain bus and a damped wet wall. Frame-by-frame
comparisons against the source check centre panning and a Doppler ratio
of 11/9. A separate one-voice test starts the first cue at sample 17,
steals it at 57 and rejects a lower-priority request at 145. It withholds
seven frames, then refills at source frame 263 and compares the resumed
samples against the recording.

## Inspect voice priority under load

Run this command in the exported workspace with Blood 0.0.19. For the
comparison, export [3341ec3](https://github.com/notakshayp/rakt/commit/3341ec382377fb89e6923c06495ff2302dba75cd)
and copy only the [consumer fixture](../examples/consumer/prism/voice_priority.blood)
into its `prism` directory. The source recording is unnecessary here.

```sh
blood run prism.voice_priority --release
```

The fixture plays two equal-priority voices through two mixer slots.
Cue 3 starts at sample 2 with higher priority. Cue 4 arrives at sample 3
and is refused. Four takes vary queue order, start sample and priority.
They report the stolen voice and the left PCM16 value at sample 2.

| Take | Before, stolen cue / PCM16 | After, stolen cue / PCM16 |
| --- | ---: | ---: |
| Ordered queue and starts | 1 / 17,377 | 2 / 14,481 |
| Reversed queue, ordered starts | 2 / 14,481 | 2 / 14,481 |
| Both voices start together | 1 / 17,377 | 2 / 14,481 |
| Older voice has lower priority | 1 / 17,377 | 1 / 17,377 |

Observed on Linux x86-64. The baseline exits 1 and the fixed run exits 0.
The original cave walk still produces 68,400 byte-identical stereo
frames and the same voice events.
Inspect `voice_priority` in the **Spatial mixer** benchmark for the same
four controls. The fixture uses four constant PCM values and an empty
room, and it measures replacement order and mixed output. Playback on a
device and the broader mixing features in [#303](https://github.com/notakshayp/rakt/issues/303)
remain separate.

## Check reflection storage across blocks

Part of [#303](https://github.com/notakshayp/rakt/issues/303). The mixer reuses the path storage reserved when it queues a voice. The query still returns the earliest eight reflections in the same order. It can insert one candidate before trimming the list.

Export the standalone SDK with Blood 0.0.19 and run

```sh
blood run prism.mixer_storage --release
```

The fixture queues one PCM16 voice in a one-wall space. The reflected path has a delay of 210 samples. It allocates the output buffers and warms one block before counting heap allocations across eight subsequent blocks. It runs the same control without a wall.

| Native Linux observation | Previous | Revised |
| --- | ---: | ---: |
| Allocations across eight warmed blocks with a wall | 8 | 0 |
| Allocations across eight warmed blocks without a wall | 0 | 0 |
| Underruns with the wall | 0 | 0 |

To exercise the previous mixer, copy only `prism/mixer_storage.blood` into an SDK export from [8a1e7ec](https://github.com/notakshayp/rakt/commit/8a1e7ecbf08b34477621904b816aaddc1803f53c). The previous fixture exits 1 because it sees eight allocations. The revised fixture exits 0. Both report the same reflected WAV BLAKE3 digest `60938ec482758e42da996b9e1609d8e5214641b6e348b2bcfbb67269c59d4c13`. Removing the wall changes the PCM.

The stock 68,400-frame cave walk also produces a byte-identical WAV. The allocation count covers a preallocated, warmed producer block. Queueing a voice, draining an owned event snapshot and growing the output buffer can allocate. For a device callback use the separate [speaker line](live-sound.md).

## Check event storage after a drain

The mixer reserves space for 256 event records upfront when it opens. The `peak_buffer_bytes` meter still counts the audio buffers listed above and excludes event storage. Draining events returns an owned snapshot and keeps the log's capacity. A native test fills the log, drops the next event, drains it and verifies that a later event is admitted without changing that snapshot or resetting the drop counter.

Run the following in a standalone export with Blood 0.0.19. Copy only the new `prism/mixer_event_storage.blood` into an SDK export from [0ca7c79](https://github.com/notakshayp/rakt/commit/0ca7c7929f8f57979d0a79ea4fa99cfb38db25d2) to exercise the previous path.

```sh
blood run prism.mixer_event_storage --release
```

The fixture queues two PCM16 cues with preallocated output, renders the first START at sample 0 and drains the log. It measures the next block, where the second cue starts at sample 32.

| Native Linux observation | Previous | Revised |
| --- | ---: | ---: |
| Allocations in the block after draining | 1 | 0 |
| Dropped events and underruns | 0 / 0 | 0 / 0 |

The previous check exits 1 and the revised check exits 0. Both produce START events at the same samples and the same WAV BLAKE3 `efee2c652c783de14aff0e8a61f4f0f31cb19379289d0d311216a20fd49741e6`. The stock 68,400-frame cave WAV also matches byte for byte. This measures rendering after draining. Creating the owned snapshot can still allocate, and device playback remains open in [#303](https://github.com/notakshayp/rakt/issues/303).

## Check simultaneous cue arrivals

Use the same standalone command and copy just the current
`prism/voice_priority.blood` fixture into an SDK exported from
[58fb096](https://github.com/notakshayp/rakt/commit/58fb0965c072493595e88a11abfd9e63942d6dbd)
for the baseline. Read `batches` from the fixture JSON.

Two cues occupy the mixer when cues 3 and 4 arrive at sample 2. Cue 4 has
the higher priority. Both versions produce a left PCM16 value of 7,240
at sample 2. In the baseline, placing cue 3 first incorrectly emitted
both a start and a steal for a cue that contributed zero samples.

| Queue order for sample 2 | Baseline receipts | Current receipts |
| --- | --- | --- |
| Lower-priority cue 3 first | Stolen 1, start 3, stolen 3, start 4 | Stolen 1, start 4, rejected 3 |
| Higher-priority cue 4 first | Stolen 1, start 4, rejected 3 | Stolen 1, start 4, rejected 3 |

When arrivals compete for slots, the mixer processes higher-priority
arrivals first and preserves queue order for ties. When slots already
fit all arrivals, start receipts stay in queue order regardless of
priority. The fixture checks both equal-priority insertion orders and
the ample-slot case. The five controls also run in the **Spatial mixer**
benchmark. The command returned 1 on the baseline and 0 after the fix
on Linux x86-64.

## Limit overlapping copies of one effect

[Issue #303](https://github.com/notakshayp/rakt/issues/303) lets a game
queue a sound with `queue_exclusive` and a nonzero repeat key. One copy
can occupy that key, including its delayed returns. A higher-priority
copy takes the slot. Equal or lower priority leaves the active copy in
place. Give unrelated effects other keys or send them through `queue`.
Both forms share the same total voice limit. The event stream reports
priority refusals and replacements as `REJECTED` and `STOLEN`.

From the separate SDK export above, use Blood 0.0.19 and the same `source.wav`.

```sh
blood run prism.mixer_repeat --release -- source.wav uncapped.wav exclusive.wav
```

For the before result, export [4d06510](https://github.com/notakshayp/rakt/commit/4d065107c133e3bdb11963ca51ce2e245c0deae4).
Copy only `prism/mixer_repeat.blood` into that SDK, replace its
`queue_exclusive(mut m,cue,key)` call with `queue(mut m,cue)`, and run
the same command without the output filenames. The fixture printed all
five starts and returned 1. The engine with exclusive admission returned 0.

The command renders the public Ember pickup through the same eight-slot
mixer both ways. With four scheduled copies on one key and one on a
second key, ordinary `queue` started all five. Exclusive admission
started three, refused two and replaced the first accepted copy at
sample 1,792 when a higher-priority copy arrived. The second key's cue
played throughout. Reversing queue order and moving the audio block
boundaries reproduced every PCM byte and receipt. All three renders
reported zero allocations, underruns, clipped samples and dropped events.
The **Mixer repeat limit** benchmark checks the same result. Listen to the
[uncapped WAV](evidence/mixer-repeat-uncapped.wav) and the
[exclusive WAV](evidence/mixer-repeat-exclusive.wav). Both are offline CPU
WAVs with 5,500 stereo frames at 24 kHz. Their measured absolute PCM16
peaks were 5,200 and 3,467, respectively. Device playback and live mix
balance remain open.

## Use the public API

1. Build [geometry](../engine/acoustic_paths.blood) from a
   `rakt.surface.Catalog`, finite axis-aligned rectangles and box rooms
   with local material state. Rebuild after surface edits. The resolved
   gain times one minus absorption determines transmission, reflected
   level and room decay. Wetness and damage come from the shared surface.
2. Call `rakt.acoustics.open` with a voice limit, source ring size and bus
   count. Queue a `Cue` with a unique live ID and absolute start sample.
   Pending and active streams share twice the playback slot count. At
   capacity, strictly higher priority steals the lowest active voice.
   Among equal-priority victims the newest start is replaced first.
   When their starts match, the later queued voice is replaced first. When
   same-sample arrivals compete for slots, priority determines receipt
   order and queue order breaks ties.
3. Ask `writable` for the contiguous logical range to supply. Pass complete
   mono PCM16 frames to `feed`, or give `feed_file` a seekable descriptor
   and validated PCM offset. A late producer skips elapsed source frames.
   Do file I/O outside the audio callback.
4. Move emitters with `move_source`. Use `bus` for an immediate change or
   `blend_buses` for a transition. Pass a listener with a unit right axis
   to `render`. The same pull API serves queued
   playback and `stereo_wav`. The host owns device submission. Drain
   `events` regularly and inspect `metrics` for dropped notices, active
   buffer cost, clipped frames and missing voice samples.
5. Use `query` independently for obstruction and response diagnostics.
   The path model uses equal-power panning, inverse distance beyond one
   metre, 343 m/s propagation and linear fractional resampling. Doppler
   ratios are bounded to 0.5–2. Launch delay is latched at the cue start
   so moving geometry does not apply pitch shift twice. Later queries
   report current geometry. Playback offsets early returns relative to
   the latched direct delay.

The model keeps up to eight earliest unobstructed single reflections.
Delays saturate at 4,095 samples, about 58.5 metres. The strongest
listener room supplies a cross-channel feedback delay with a boundary
fade. The simulation updates paths at block boundaries. The convenience
`render` function allocates its returned block. A low-latency host can
supply preallocated output to `render_into` on a worker before device
submission.

## Blend between bus settings

Part of [#303](https://github.com/notakshayp/rakt/issues/303).
`bus_snapshot` returns an owned list of the last completed gains in bus
order. Save that list or pass it to `blend_buses` with a duration in
mixer samples. The mixer moves each gain linearly toward its target.
A 960-sample blend takes 40 ms at 24 kHz. The last sample of the blend
uses the target exactly, whether the host renders a single block or
splits it. Retargeting starts from the current gains. An immediate
`bus` change cancels the blend for that bus alone. A zero duration
applies all target gains immediately.

The list must contain one gain per bus, each finite and between zero and
one. The maximum duration is 1,440,000 samples (60 seconds). An invalid
target leaves the current mix intact. Call these functions on the
same producer that renders the mixer. Previously stored room feedback
continues to decay after a bus gain changes.

Run the standalone [pickup comparison](../examples/consumer/prism/mixer_bus_blend.blood)
with Blood 0.0.19. Use the SDK export above, including its copy of
`docs/evidence/ember.wav` as `source.wav`.

```sh
blood run prism.mixer_bus_blend --release -- source.wav bus-cut.wav bus-blend.wav
```

Both clips reproduce the same 5,500 Ember pickup frames through the
CPU mixer. At sample 896, the first clip mutes the bus immediately
and the second starts a 960-sample blend.

| Native Linux observation | Immediate mute | Blend |
| --- | ---: | ---: |
| One-sample jump at the transition, PCM16 steps | 7,578 | 186 |
| Underruns | 0 | 0 |

[Immediate mute](evidence/mixer-bus-cut.wav) · [40 ms blend](evidence/mixer-bus-blend.wav)

The immediate mute clip matches a separate render on
[b84f21c](https://github.com/notakshayp/rakt/commit/b84f21c5b63844bdc90aab096a9d58d0120d96dd)
byte for byte. The existing 68,400-frame cave walk also matches across
the two builds.

The **Mixer bus blend** row in the shared benchmark checks the expected
gain on every sample, exact output across different block splits, and
zero heap allocations in the preallocated render blocks. These are
offline CPU captures. Device playback and loudness remain open.
