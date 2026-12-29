# Live sound

[Device line](../engine/speaker.blood) · [Music](../engine/music.blood) · [Headphones](../engine/headphones.blood) · [Example](../examples/consumer/prism/listen.blood) · [Check](../bench/listen.blood)

These parts carry the [spatial mixer](spatial-audio.md) to a sound device. The game writes ahead on its own thread, and the device reads whenever it wants. Neither waits for the other.

![Loudness of both ears and the music's level during a walk into a cave](evidence/live-sound.png)

The picture shows what two pretend devices played. [Listen to the part before the device goes away](evidence/live-sound.wav).

## From mixer to device

1. Make a `line` with room for some frames and an `ear` for the device. The ear waits for `prime` frames before it starts, which sets the delay.
2. Each game tick, mix a block, pass it through `limit` and `convert`, then `push` it.
3. In the device callback, call `pull`. It takes no lock and no memory, and it always fills the buffer.

When frames run out, the sound fades within 96 frames instead of clicking. `gaps` and `silent` count it.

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

## Limits

- Connecting `pull` to Core Audio, hearing it on a real device and measuring its true delay are not done. The Mac games still use `NSSound`.
- Songs use a simple 4-bit code. It keeps about 30 dB between music and noise, less than a modern music codec.
- The mixer works at 24,000 Hz, so nothing above 12,000 Hz is heard.
