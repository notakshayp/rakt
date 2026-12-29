# WAV sounds

`rakt.assets.sound(bytes,most)` reads a mono or stereo WAV file into 16-bit steps. It is part of [#338](https://github.com/notakshayp/rakt/issues/338). The code is in [import_sound.blood](../engine/import_sound.blood).

```blood
let s = rakt.assets.sound(file.view_of(),48000*60) ?? return .None
// s.rate, s.channels, s.frames and s.pcm
```

`pcm` holds one whole number from -32,768 to 32,767 per sample, as `[i64]`. Stereo samples alternate left and right. [`rakt.music.pack`](live-sound.md) takes stereo in this form. The mixer's `feed` takes mono as little-endian bytes instead, so convert before calling it.

## What it reads

| Sample form | Conversion |
| --- | --- |
| 8-bit unsigned | Subtract 128 and multiply by 256 |
| 16-bit signed | Unchanged |
| 24 and 32-bit signed | Round to the nearest 16-bit step |
| 32-bit float | Multiply by 32,768 and round to the nearest step |

Halfway between two steps goes up, toward the larger number. Values past either end clip to -32,768 or 32,767, so a float of 1.0 gives 32,767. There is no dither. The same signal gives the same steps from 24-bit, 32-bit and float files. FFmpeg drops the low bits of deep integers instead of rounding, so its 16-bit output can be one step lower.

The format chunk can be plain (16 or 18 bytes) or `WAVE_FORMAT_EXTENSIBLE` (40 bytes). Rates from 8,000 to 192,000 Hz are allowed, and nothing is resampled.

## Limits and refusals

`most` is the largest number of frames you accept. The reader checks it, and the whole file layout, before it allocates samples. The result takes 8 bytes per sample, so at most `most` × 16 bytes for stereo.

The result is `.None`, without a reason, for:

- a RIFF size that differs from the file's length, a chunk that runs past the end, or a missing padding byte
- a block alignment or byte rate that disagrees with the channels, bits and rate
- a missing, empty or repeated `data` chunk, a repeated `fmt ` chunk, or `data` before `fmt `
- a float that is NaN or infinite
- more than two channels, 64-bit floats, compressed forms, and extensible files that use fewer bits than they store

Other chunks, such as `LIST` and `fact`, are skipped without checking their contents. The speaker positions in an extensible header are not used. Loop points are not read.

`rakt.assets.wav` still finds the samples of a mono 16-bit file without copying them.

## Check it

In an [exported SDK](visibility.md), run `blood run wavcheck.main --release`. The **WAV forms** row in the [shared suite](benchmarks.md) runs the same command.

It reads [ten short files](../examples/consumer/wavcheck/sounds) made for this check. FFmpeg 6.1.1 and SoX 14.4.2 each wrote five, from a synthetic chirp that goes past full scale. The [expected samples](../examples/consumer/wavcheck/sounds/reference.json) do not come from this reader: libsndfile 1.2.2 read the stored values, and a separate script applied the rule above with exact fractions.

All 1,515 samples must match. The check then damages each file 400 times and cuts it at every length, once as is and once with the RIFF size corrected. It also puts NaN and both infinities in place of every float sample. A damaged file must give a sound within the limit or a refusal. Every cut file and every value that is not finite must be refused.
