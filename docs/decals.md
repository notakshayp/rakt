# Decals

[Code](../engine/decals.blood) · [Example](../examples/consumer/prism/marks.blood) · [Check](../bench/marks.blood)

`rakt.decals` puts pictures on surfaces that already exist, such as bullet holes, tyre tracks, dirt and signs. They change color, bumps and roughness, and the mesh below stays as it is. This is the CPU reference that the Metal renderer will follow.

![A bare yard, the same yard with 10,000 decals, and the figure bent two ways](evidence/decals.png)

## Use it

1. Make each picture with `art`. It keeps smaller copies for distant views.
2. Create a `pool` with room for a fixed number of decals.
3. Call `place` with a `Decal`. Give its place and directions in the owner's space at rest. Owner 0 is the still world.
4. For a visible point, call `lay` with the owner, the place at rest and the surface. It returns the new color, direction and roughness.

A point's place at rest comes from the undeformed mesh. Decals therefore follow anything that moves, turns or bends.

- **Order:** higher layers lie on top. Within a layer, newer ones do. A point shows at most 16. Both the fast and exhaustive paths set `over` only when more than 16 marks actually cover this point. A nearby mark on a different surface does not count.
- **Limits:** `slope` sets the steepest angle and so the largest stretch. `kinds` picks the surfaces that take a decal.
- **Time:** `life` and `fade` make a decal disappear, and `sweep` removes it.
- **Full pool:** the oldest decal of the lowest layer makes room. A new decal never pushes out a higher layer.
- **Streaming:** `take` removes a region for storage. `back` returns each decal in its old order.
- **Drawing:** `drawing` lists the decals large enough to see, with one group for each layer.

## Check it

The **Decals** row in the [shared suite](benchmarks.md) runs the example. In an exported SDK:

```sh
blood run markscheck.main --release
```

| Measured with 10,000 decals | Result |
| --- | ---: |
| Points that differ from asking every decal | 0 |
| Pictures that differ when the search cells have another size | 0 of 4 |
| Points on the drum and the figure that changed in motion, of 2,400 | 0 |
| Decals on the excluded glass, or on the back of the wall | 0 |
| Largest stretch, with a limit of 2 | 1.99 |
| Marked pixels lost when bodies switch to a coarse mesh | 4.7% |
| Points that changed after storing and returning 4,394 decals | 0 |
| Memory, with room for 12,000 | 7.2 MB |
| Placing one, p95 | 0.5 µs |
| One point | 2.3 µs |
| One point when asking every decal | 190 µs |

Times are from one core of a shared Linux x86-64 virtual machine.

## Limits

- The Metal renderer does not draw decals yet. GPU time and memory are not measured. [`rakt.kernels.lay_marks`](shared-shaders.md) lays them on a graphics device, tried on a software one.
- Losses with a coarse mesh are at the edges of marks, where its flat sides differ from the round body.
- 28 of 3,919 points had more than 16 decals. Those at the bottom were left out.
- The caller supplies the place at rest for bent meshes.
