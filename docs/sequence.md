# Cutscenes on a timeline

[Player](../engine/sequence.blood) · [Scene data](../examples/consumer/prism/homecoming.json) · [Example](../examples/consumer/prism/theatre.blood) · [Check](../bench/theatre.blood)

`rakt.sequence` plays scenes that you write as data: cameras, characters, properties, sounds, captions and events. The same tick always looks the same, whether you played up to it, jumped to it or filmed it.

![Six moments of a scene in which two people meet at a door](evidence/sequence.png)

This CPU view uses the Blender figure from [model import](models.md). Captions are part of the data, and the game draws them.

## Write a scene

Times are ticks, 120 a second. A `Library` holds several sequences, so one can nest inside another.

| Track | Holds |
| --- | --- |
| `shots` | Camera place, target and lens. `Hold` cuts at the next key, and `Line` or `Smooth` glides. |
| `moves` | Position, turn and scale of a target |
| `acts` | A clip on a character, with its start, speed and repeat length |
| `dials` | A named number, such as how far a door is open |
| `sounds`, `captions` | A cue with its exact playback time, or a line of text |
| `events` | Something that happens once |
| `nests` | Another sequence, played inside this one |

Parts have a `Span` with `ease_in` and `ease_out`. Overlapping parts of the same target blend by weight. Call `problem` after loading. It names the first mistake and where it is.

Mark an event as `lasting` if the world depends on it, such as an unlocked door. Lasting events still happen when the player skips. Others, such as a creak, are passed over.

## Play it

```blood
let player = rakt.sequence.play(library,1) ?? return .None
for e in rakt.sequence.advance(library,mut player,ticks) { happen(e) }
let now = rakt.sequence.evaluate(library,1,player.tick) ?? return .None
let view = rakt.sequence.camera(now,own)
```

`camera` blends from the player's own view at the start and back to it at the end, so control returns without a jump. `seek` goes to any tick and `skip` jumps to `skip_to`. Going back never repeats an event. Save the `Player` with the game to continue the exact scene.

To film a scene, evaluate the ticks you need and draw each one. No warm-up is necessary.

## Check it

The **Cutscene timeline** row in the [shared suite](benchmarks.md) runs a 20 second scene. In an exported SDK:

```sh
blood run stagecheck.main --release
```

| Measured | Result |
| --- | ---: |
| Jumps in mixed order compared with playback | 161 of 161 states match |
| Film frames, read back from disk | 41 of 41 match |
| Event order at five playback rates, saved and loaded midway | the same, each event once |
| Skip after 2.5 seconds | 3 lasting events kept, 2 passing ones dropped |
| Sound position | exact |
| Camera at the end, from the player's own | 0 m apart |
| Working out one tick | 0.3 µs |

Time is from one core of a shared Linux x86-64 virtual machine.

## Limits

- There is no visual timeline editor yet. That belongs to the [level editor](https://github.com/notakshayp/rakt/issues/184).
- The timeline says which sounds play and from where. The game passes them to the [mixer](spatial-audio.md).
- Anything driven by physics during a scene is not rewound by `seek`.
