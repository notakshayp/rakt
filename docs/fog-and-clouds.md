# Fog and clouds

[Fog](../engine/haze.blood) · [Clouds](../engine/clouds.blood) · [Example](../examples/consumer/prism/mist.blood) · [Check](../bench/mist.blood)

`rakt.haze` is fog that lamps and the sun shine through. `rakt.clouds` is a cloud layer to look at from the ground, from inside or from above. Both are CPU references that the Metal renderer will follow.

![A lamp in a foggy room, sunlight through an open door, clouds from below and from above](evidence/fog-and-clouds.png)

## Fog

Describe the fog with a `Medium`: air that thins with height, soft `Puff` boxes and balls, and `Cells` from a simulation such as smoke.

1. `boxes` makes the grid. 64 × 36 × 48 boxes take 10.7 MB here.
2. `solid` finds the farthest wall in each column, from the depth picture.
3. `fill` lights the boxes with the lamps and shadows from [`rakt.lamps`](lamps.md).
4. `through` gives the light that fog adds in front of a pixel, and the part of the pixel that still shows.

Each frame looks at slightly different places and keeps most of the frame before, which smooths the steps. Where light changes a lot, the old value goes away fast. Call `forget` after a cut.

## Clouds

A `Layer` has a bottom, a top and a `cover`, the part of the sky that is closed. `look` follows one ray and returns light, what shows through, and the distance. Give it a different `shift` for each pixel so that steps do not line up as bands.

`shade` draws the shadows of the clouds on the ground as a flat map. `sunny` reads it.

## Check it

The **Fog and clouds** row in the [shared suite](benchmarks.md) runs the example. In an exported SDK:

```sh
blood run mistcheck.main --release
```

| Fog, against 300 steps a ray | Result |
| --- | ---: |
| Mean difference with a lamp at rest | 2.3% |
| Mean difference with sunlight through the door | 3.4% |
| Mean difference while the lamp moves | 13% |
| Largest difference of one ray, of the mean light | 27% |
| The same without the frame before | 36% |
| Light left 4 frames after the lamp goes out | 2.0% |
| Light left after 12 frames | 1.0% |
| Light in a closed room beside the sunlit one | 0 |
| Filling all boxes, p95 | 43 ms, or 12 ms [on every core](frame-crew.md#share-the-picture-systems) |

| Clouds, against 800 steps a ray | Result |
| --- | ---: |
| Mean difference in light, 300 rays from three places | 4.8% |
| Mean difference in what shows through | 0.0002 |
| Shadow map against looking at the sun | 0.023 |
| Cover asked for against cover seen | Within 0.02 |
| One ray of 64 steps | 6.4 µs |

The cloud comparison averages 16 shifts, as neighbours and frames do in a picture. Times are from one core of a shared Linux x86-64 virtual machine.

## Limits

- The Metal renderer does not use this yet. GPU time and memory are not measured. The CPU versions are too slow for play.
- Moving light trails slightly, as the third row shows.
- Fog boxes are coarse. The edge of a sunbeam shows soft steps.
- Clouds do not move with the wind by themselves. Change `x` and `z` of the layer.
- Light bounces inside clouds are an estimate, not a full simulation.
