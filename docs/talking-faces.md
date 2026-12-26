# Talking faces

[Code](../engine/faces.blood) · [Example](../examples/consumer/prism/talk.blood) · [Check](../bench/talk.blood)

`rakt.faces` moves a mesh with up to four bones for each vertex and any number of shapes, and decides how a face acts: speech, blinks, gaze and moods. This is the CPU reference that the Metal renderer will follow.

![A character at rest, saying ah and oo, blinking, closing the lips for m, and smiling](evidence/talking.png)

## Move a mesh

1. Import a model with [`rakt.gltf`](assets.md). Its parts hold four weights for each vertex and all shapes.
2. `mesh` prepares a part. It stores only the vertices that a shape moves.
3. Make a `stand` for each character, and one matrix for each `bone`.
4. `change` brings the stand to its new shape once a frame. The camera, shadows and reflections share `now` and `out`.

`before` holds the place of each vertex a frame ago, for motion blur and reconstruction. Pass `fresh` after a cut.

## Act

- **Speech:** `speak` turns timed mouth shapes into amounts. Neighbouring sounds run into each other, and the lips always close for M, B and P.
- **Eyes:** `gaze` jumps to a new target as real eyes do and follows small movements smoothly. Blinks come by themselves, at uneven times.
- **Moods:** `mood` lets a smile or a frown come and go.

The amounts are plain numbers, so add them to those of an animation clip as you like.

## Check it

The **Talking faces** row in the [shared suite](benchmarks.md) runs the example. In an exported SDK:

```sh
blood run talkcheck.main --release
```

The face has 21,441 vertices, three bones and 11 shapes.

| Faces | Vertices | One frame, p95 | Frames over 16.7 ms | Largest difference | Memory |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 21,441 | 0.25 ms | 0 of 120 | 8 µm | 3.6 MB |
| 32 | 686,112 | 8.1 ms | 0 of 120 | 11 µm | 57 MB |
| 256 | 5,488,896 | 83 ms | 24 of 24 | 10 µm | 441 MB |

The difference is from the plain way in double precision, which moves every vertex by every shape. It comes from shapes that move a vertex by less than 10 µm, which are not stored.

| Measured in five seconds of speech | Result |
| --- | ---: |
| Shape entries stored, of 235,851 | 25,444 |
| Gap between the lids in a blink | 0 mm |
| Gap between the lids when open | 8.8 mm |
| Lips for M | Closed |
| Lips for ah | 21 mm apart |
| Vertices with a wrong place a frame ago | 0 |

Times are from one core of a shared Linux x86-64 virtual machine.

## Limits

- The Metal renderer does not do this work yet. GPU time is not measured.
- 256 full faces need several cores, or simpler meshes for those far away.
- The caller supplies the times and shapes of speech. Nothing listens to a recording.
- Shapes move in straight lines, so a half-closed lid lies slightly inside its arc.
- In the example the hair and the light on the skin stay as they are at rest.
