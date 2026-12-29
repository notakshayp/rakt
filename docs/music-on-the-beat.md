# Music on the beat

[Score](../engine/score.blood) · [Songs](../engine/music.blood) · [Example](../examples/consumer/scorecheck/main.blood) · [Check](../bench/score.blood)

`rakt.score` plays music by musical time. The game asks for a battle, and it starts on the next beat or bar, on its exact frame. This is a CPU module that returns stereo frames. Nobody has judged the result by ear yet.

[Listen to the change](evidence/score-change.wav). The game asks at 1.10 s, in the middle of the first bar. The battle starts at 1.80 s, on the second bar.

## Describe a song

1. Pick a tempo from 20 to 400 and 1 to 16 beats in a bar. The whole song keeps both.
2. Ask `beat_at(tempo,rate,bars*beats)` how many frames a section of some bars has.
3. Make one stem of that length for each layer. Pack it with `rakt.music.pack` and let it loop from frame 0 to its last frame.
4. Put the stems into a `Section`, in the same order in each section, and call `player`.

A song has 1 to 64 sections of 1 to 256 bars, and 1 to 16 layers. `player` returns `None` for anything else, for a tempo that is not finite, and for a stem with another length, rate or loop.

## Change it

| Call | Effect |
| --- | --- |
| `section(p,1,.Bar)` | Section 1 starts from its first frame on the next bar. A section repeats until another is asked for. |
| `layers(p,0b0011,4,.Beat)` | From the next beat the first two layers go to full and the others to silence, over four beats. With 0 beats it takes 4 ms. |

- A beat whose frame has not been played yet still counts. A request made exactly on a bar happens at once.
- **The newest request wins.** It replaces a waiting request of the same kind, also its beat or bar. Requests for sections and for layers wait apart, so one never cancels the other.
- Asking for the section that already plays takes a waiting change back. The music goes on.
- New layers go on from the level they find, also in the middle of a fade.
- Requests before the first frame choose how the music starts. Without them it is section 0 with all layers.
- A refused request returns `false` and changes nothing.

A change on a beat within a bar starts a new bar there. The beats themselves keep their grid.

## Hear about beats

`take_beats` fills a list with the beats played since the last call. Each has its frame since the start, its number, the section, and the bar and beat within the section. `started` marks the first beat of a new section. Beat 0 is the start of a bar.

The list holds 64 beats. Later ones are dropped, and `take_beats` returns how many. The game hears of a beat when its frame is rendered, which is before the player hears it. Compare `at` with the frame the device plays.

## How it stays exact

- **No drift.** A beat's frame is its number × 60 × rate ÷ tempo, rounded to the nearest frame. Nothing is added up. The division itself adds less than a thousandth of a frame in the first year. At 133 beats a minute and 24,000 Hz, adding rounded steps would be 540 frames, or 22 ms, early after an hour.
- **Loops follow the grid.** A pass can last one frame more or less than the stem. The stem then repeats its first frame or leaves out its last one.
- **Changes fade over 4 ms**, beginning on the beat. The two sections keep equal power, so the same tone in both can be up to 3 dB louder for that moment. The start of a sharp drum on the first beat is softened too, also when the music starts. A loop has no fade.
- **The old section's next downbeat can be heard.** It plays on for 4 ms from the beat, at first almost at full level. From battle to calm, the drums peak at 0.351 in that time, where calm alone peaks at 0.022. All layers peak at 0.421 instead of 0.246. Prefer a soft first beat in loud sections, or test the change by ear.
- **Blocks do not matter.** `render_into` calls `next` for each frame, so any block size gives the same frames. One call plays at most 1,048,576 frames. For more it returns `false`, empties the list and plays nothing.

## Check it

The **Music on the beat** row in the [shared suite](benchmarks.md) runs the example. In an exported SDK:

```sh
blood run scorecheck.main --release
```

It writes its own song of two sections and four layers at 133 beats a minute, and the clip above to `score-results/change.wav`. The targets are constants in the example and were chosen before its first run.

| Measured | Target | Result |
| --- | ---: | ---: |
| Start of the battle against its bar | 0 frames | 0 frames |
| Frames after the fade that differ from the battle played alone | 0 of 64,866 | 0 of 64,866 |
| Beats from the exact time, over a played hour | 0.5 frames | 0.496 frames |
| 215,816 positions at 3 tempos, up to 24 hours, against exact fractions in Python | all | all |
| Block sizes with the same output, from 1 to 81,870 frames | 6 of 6 | 6 of 6 |
| Wrong songs and requests refused | 17 of 17 | 17 of 17 |
| Heap allocations while playing | 0 | 0 |
| Two songs with eight layers at 48,000 Hz, share of one core | 5% | 2.4 to 4.0% |
| The same, p95 of a 10 ms block | 0.5 ms | 0.27 to 0.48 ms |

The largest step between two frames at the change must not exceed the largest step inside the two sections:

| To | Layers | At the change | Inside calm | Inside battle | With a cut instead |
| --- | --- | ---: | ---: | ---: | ---: |
| Battle | All | 0.030 | 0.050 | 0.272 | 0.037 |
| Battle | Without drums | 0.028 | 0.046 | 0.072 | 0.037 |
| Battle | Held bass and chords | 0.013 | 0.016 | 0.036 | 0.037 |
| Battle | Drums | 0.032 | 0.040 | 0.272 | 0.0002 |
| Calm | All | 0.062 | 0.050 | 0.272 | 0.053 |
| Calm | Without drums | 0.017 | 0.046 | 0.072 | 0.054 |
| Calm | Held bass and chords | 0.014 | 0.016 | 0.036 | 0.054 |
| Calm | Drums | 0.055 | 0.040 | 0.272 | 0.004 |

The held notes prove that the fade is needed: a cut there makes a larger step than anything inside the music. The way to calm with drums does better with a cut, because the fade lets the start of the battle's kick through.

Times are from several runs on a shared Linux x86-64 virtual machine. The highest share came from the full suite, on a noisier run. The slowest block took between 0.4 and 3.1 ms in different runs. Nothing was measured on a Mac.

## Limits

- Not here yet: short pieces in key, saving the place in the music, and playing on a sound device.
- There is one tempo for a song, and no count in thirds or swing for the game.
- Silent layers cost as much as loud ones, because they play on to stay in step.
- A layer that is switched off on the same beat as a new section can let up to 4 ms of the new one through while it falls.
- Layers are added without a limit. Leave room, or use the limiter in [live sound](live-sound.md).
- Make songs with `rakt.music.song`, which checks its data.
- Music does not step back for speech here, as `rakt.music.next` can.
- The game may ask between blocks only. It cannot ask for a frame inside a block that was already rendered.
