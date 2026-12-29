# Sample rates

[Converter](../engine/resample.blood) · [Tests](../engine/resample_tests.blood) · [Example](../examples/consumer/ratecheck/main.blood) · [Check](../bench/rates.blood)

`rakt.resample` changes the rate of a whole mono or stereo sound, for example a 44,100 Hz recording for the 24,000 Hz mixer. It takes interleaved signed 16-bit steps in `[i64]`, the form `rakt.music.pack` takes.

![A rising tone from 48,000 to 24,000 Hz. Dropping frames folds it back down, the converter stops it](evidence/sample-rates.png)

A tone rises from 0 to 24,000 Hz. At the left every second frame was dropped, so the tone comes back down as a wrong one. At the right it went through the converter. The height of the picture is 12,000 Hz. [Listen to both](evidence/sample-rates.wav), but turn the volume down first.

## Use it

```blood
let .Ok(s) = rakt.resample.convert(pcm,2,44100,24000,2000000) else { return .None }
let song = rakt.music.pack(s.pcm.view_of(),s.rate,0,0)
```

The last number is the most output steps you accept, counted over all channels. `rakt.resample.plan` tells the length and the size of the filter without converting.

Known rates are 8,000, 11,025, 12,000, 16,000, 22,050, 24,000, 32,000, 44,100, 48,000, 64,000, 88,200, 96,000, 176,400 and 192,000 Hz. Any two of them work together, by an exact fraction.

| Refused with | When |
| --- | --- |
| `rate` | A rate is not in the list |
| `channels` | Not one or two channels |
| `length` | No frames, more than 268,435,456, or steps that do not fit the channels |
| `limit` | The result would have more steps than you accept |
| `sample` | A step is outside -32,768 to 32,767 |

All of this is checked before any memory is taken.

## Rules

- **Length.** `frames * to / from`, rounded up. Every output frame lies inside the sound. Going to another rate and back can add frames, at most 23, from 192,000 to 8,000 Hz and back. Keep the original length and cut to it.
- **Place.** Output frame `j` belongs to the time of input frame `j * from / to`. The filter is symmetric, so there is no delay to remove.
- **Edges.** Silence surrounds the sound. The filter reaches 80 frames of the lower rate to each side, 3.3 ms at 24,000 Hz. A sound that starts or ends abruptly changes within that distance.
- **Rounding.** To the nearest step, halves away from zero. No dither.
- **Clipping.** Steps beyond 16 bits stop at the limit. `clipped` counts them. A sound near full scale can clip because filtering changes its peaks, so leave some room.
- **Equal rates.** The same steps come back.

## Method and targets

The filter is a sinc with a Kaiser window, split into one row of weights per output phase. See J. F. Kaiser, *Nonrecursive digital filter design using the I0-sinh window function* (1974), and R. E. Crochiere and L. R. Rabiner, *Multirate Digital Signal Processing* (1983).

Weights are whole numbers with 30 bits after the point. Sums are exact, and each row adds up to exactly one, so a steady level stays the same. The targets below were set before anything was measured. The limit is half of the lower rate.

| Target | Set | Measured |
| --- | ---: | ---: |
| Level from 0 to 0.91 of the limit | within 0.01 dB | 0.00003 dB |
| Everything from the limit up | 100 dB down | 110.1 dB down |
| Band between the two | 9% of the limit | as set |

At 44,100 Hz the flat part ends at 20,065 Hz, and at 24,000 Hz at 10,920 Hz. The measured column is the worst of six rate pairs, read from the filter's weights on 400 frequencies in each band. The unit tests repeat this on a coarser grid. A 16-bit result cannot show 100 dB by itself. There, a blocked full-scale tone leaves at most one step.

## Check it

The **Sample rate conversion** row in the [shared suite](benchmarks.md) converts tones, a sweep and an impulse between ten pairs of rates, twice. In an exported SDK:

```sh
blood run ratecheck.main --release
```

| Measured on the 16-bit result | Required | Result |
| --- | ---: | ---: |
| Level of 60 tones | within 0.01 dB | 0.0001 dB |
| Shift of 60 tones | within 10 ns | 0.04 ns |
| Noise below a tone at 0.9 of full scale | 90 dB | 93.6 dB |
| Full-scale tones above the limit | 1 step | 1 step |
| Each of those tones with frames dropped | over 30,000 steps | 32,767 steps |
| Sweep against the exact sweep, 16,200 frames | 1 step | 1 step |
| Stereo steps that differ from mono | 0 of 204,300 | 0 |
| Impulses on their exact frame and symmetric | 10 of 10 | 10 |
| Against SciPy 1.18.1, 48 frames | 1 step | 0.63 steps |
| Against python-soxr 1.2.0, up and down | 2 and 1 steps | 1.78 and 0.44 steps |
| Second run | same bytes | same |

SciPy's `scipy.signal.resample` is exact for sounds that repeat, and these do. Our own rounding makes up to half a step of the difference. soxr at quality VHQ loses 0.0013 dB at 17,989 Hz from 44,100 to 48,000 Hz. That is 1.4 steps of that tone, so this row allows two. The example holds 24 reference frames for each of the four rows. Both tools ran outside this repository.

A separate run against SciPy covered all 182 pairs of different rates with three tones each. The largest difference in 2,083,477 frames was 0.70 steps.

## Time and memory

Ten seconds of stereo noise on one core of a shared Intel Xeon at 2.30 GHz under Linux, the median of five runs with the filter built each time:

| From | To | Time | Filter |
| ---: | ---: | ---: | ---: |
| 44,100 | 48,000 | 87 ms | 205 kB |
| 48,000 | 24,000 | 78 ms | 2.6 kB |
| 48,000 | 44,100 | 85 ms | 207 kB |

The filter never needs more than 3.4 MB. The result takes eight bytes a step.

## Limits

- It converts whole sounds while loading. For a live device use `rakt.speaker.rate`, which works block by block.
- A loop's end does not see its start. A loop can only keep an exact seam when its length is a multiple of `from / gcd(from, to)` frames, because other lengths end between two output frames. From 44,100 to 24,000 Hz that is 147. Repeat a multiple of it that covers 80 frames of the lower rate on both sides, convert, and cut the added part off. For example 1,470 frames with 147 more on each side become 960, and frames 80 to 879 are the loop.
- Other rates, more than two channels and floating-point samples are refused or need another path.
- The mixer still works at 24,000 Hz, so nothing above 12,000 Hz is heard there.
- Times on a MacBook Air are not measured.
