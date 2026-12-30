# Live sound

[Device line](../engine/speaker.blood) · [Music](../engine/music.blood) · [Headphones](../engine/headphones.blood) · [Example](../examples/consumer/prism/listen.blood) · [Check](../bench/listen.blood)

These parts carry the [spatial mixer](spatial-audio.md) to a sound device. The game writes ahead on its own thread, and the device reads whenever it wants. Neither waits for the other.

![Loudness of both ears and the music's level during a walk into a cave](evidence/live-sound.png)

The picture shows what two pretend devices played. [Listen to the part before the device goes away](evidence/live-sound.wav).

## From mixer to device

1. Make a `line` with room for some frames and an `ear` for the device. The ear waits for `prime` frames before it starts, which sets the delay.
2. Each game tick, mix a block, pass it through `limit` and `convert`, then `push` it.
3. In the device callback, call `pull`. It takes no lock and no memory, and it always fills the buffer.

When frames run out, the sound fades within 96 frames instead of clicking. `gaps` and `silent` count it. If a frame in the writable prefix cannot be stored as two finite float32 samples, `push` returns zero and publishes none of that prefix. Already queued audio stays readable. The producer can repair the block and retry.

`convert` clears its output if either input channel contains a nonfinite sample. It keeps the resampler history and fractional phase at the previous block boundary, so retrying the corrected input resumes from the same position. A valid block can also produce zero frames when downsampling a short input.

When a device goes away, keep mixing and let `push` drop what does not fit. The music and the game stay on time. When a device comes back, call `drop_waiting`, make a new `ear`, and make a new `rate` if its speed is different.

## Music

- `pack` stores stereo music in about a quarter of its size, and `song` opens it. Every block of 512 frames opens on its own.
- A song loops from one exact frame to another.
- `play` fades to another song with even loudness. Going back during a fade picks the old song up where it is.
- `next` takes the loudness of speech. Music steps back within 40 ms and returns after about a second.
- A game can set `depth` and `gain` on a deck and read the fields of a song. The compiler refuses other changes, so a song or deck always comes from `song` or `deck`.

## Headphones

Call `rakt.acoustics.headphones` on the mixer when the player wears them. The far ear then hears later and duller, and sound from behind is softer in the treble. It is a model of a round head, not a measured one.

## Check it

The **Live sound path** row in the [shared suite](benchmarks.md) plays a 14 second walk twice. In an exported SDK:

```sh
blood run listencheck.main --release
```

| Measured | Result |
| --- | ---: |
| Gaps on a 48,000 Hz and then a 44,100 Hz device | 0 and 0 |
| Delay from a step's sample to the device | 26.9 and 22.9 ms |
| Steps that start on their exact sample | 28 of 28 |
| Clipped frames | 0 |
| Music level while the guide speaks | 35% |
| Size of the two songs | 292,800 of 1,152,000 bytes |
| Far ear, source at the right | 0.75 ms later, 5.6 dB quieter |
| Mixing one tick of 16.7 ms, p50 / p95 | 0.08 / 0.09 ms |
| Callback with real threads, p99 of 5.33 ms | 0.002 ms, 0 gaps in 562 calls |

The game is up to 12 ms late in some ticks on purpose. Times are from a shared Linux x86-64 virtual machine, where no sound device exists.

## Refuse invalid device samples

Use Blood 0.0.19. Export the [standalone SDK and Ember recording](spatial-audio.md#reproduce-the-comparison), then run:

```sh
blood run prism.speaker_blocks --release -- source.wav
```

The fixture mixes an existing Ember pickup, gives the device 128 valid frames
and then attempts another 128. It tests a NaN in the left channel of the
final frame and a finite right-channel value of `1e300`, which becomes infinity
when narrowed to float32. A simulated 384-frame callback then reads the queue
and fades toward silence. This uses the engine's real mixer and callback code.

To reproduce the baseline, export [a33f10b](https://github.com/notakshayp/rakt/commit/a33f10bd41da99bc9e7af142cb5e179cbf57b398)
and copy only `examples/consumer/prism/speaker_blocks.blood` from this revision
into that export's Prism package. Run the same command.

| Each malformed block, Linux x86-64 | Before | After |
| --- | ---: | ---: |
| Frames accepted from the malformed block | 128 | 0 |
| Queued frames after the attempted write | 256 | 128 |
| Nonfinite frames in the callback | 129 | 0 |
| Sound after retrying the clean block | WAV encoding refused | Byte-identical to the clean callback |

The clean and repaired callbacks yield PCM16 WAV CRC32 `3738124215`. Both
paths allocate zero times in the producer and callback. The simulated device
always pulls 128 more frames than it was given, so both paths count one gap.
This checks the software queue and leaves physical playback unmeasured.

## Refuse invalid resampler input

For [#303](https://github.com/notakshayp/rakt/issues/303), export the same SDK
and `source.wav` as above and use Blood 0.0.19.

```sh
blood run prism.speaker_rate --release -- source.wav
```

The fixture resamples 256 stereo frames from the existing Ember pickup at
24 kHz to 44.1 kHz. It sends 127 input frames first, then a block whose
last left-channel sample is nonfinite. It retries the unmodified block and
compares its PCM bytes with the same part of an uninterrupted conversion.
The odd split exercises the converter's fractional phase. The check looks
for zero output from the malformed block and 237 matching retry frames.

To reproduce the baseline, export [5a28b80](https://github.com/notakshayp/rakt/commit/5a28b80f07fb5541505f029fbacb81adb2afc4e7)
and copy only `examples/consumer/prism/speaker_rate.blood` from this revision
into that export's Prism package. Run the same command.

| Native Linux x86-64 result | Baseline | Validated conversion |
| --- | ---: | ---: |
| Output from the malformed input block | 237 frames, 2 nonfinite | 0 frames |
| Frames with nonfinite output in the 237-frame clean retry | 86 | 0 |
| Retry PCM matches the uninterrupted conversion | No | Yes |
| Exit code | 1 | 0 |

Both runs emitted 234 warm-up frames. The fixture computed CRC32
`1777916473` for the uninterrupted reference PCM and its matching retry.
The check also runs as **Resampler sample validation** in the
[shared suite](benchmarks.md). It measures software PCM without a physical
audio device.

## Limits

- Connecting `pull` to Core Audio, hearing it on a real device and measuring its true delay are not done. The Mac games still use `NSSound`.
- Songs use a simple 4-bit code. It keeps about 30 dB between music and noise, less than a modern music codec.
- The mixer works at 24,000 Hz, so nothing above 12,000 Hz is heard.
