# One draw list

[Code](../engine/drawlist.blood) · [Example](../examples/consumer/prism/borough.blood) · [Check](../bench/borough.blood)

`rakt.drawlist` decides what a view draws, and why. It joins savings that were separate before: it leaves out what is outside, hidden or facing away, takes simpler meshes far away, and draws equal things together. This is the CPU version. It also serves as the reference for the Metal renderer.

![A street and a hill in a town of 100,000 things, with plans of what was drawn](evidence/draw-list.png)

In the plans, green things were drawn, orange ones are hidden, and dark ones lie outside the view. The white dot is the eye.

## Use it

1. Turn each mesh into a `level`, from fine to coarse, and give the error of the coarse ones in metres. A `model` holds the levels.
2. Put all `Thing`s into a `world`.
3. Call `begin`. It returns what was visible a frame ago. Draw that.
4. Pass its depth to `finish`. It returns what came into view. Draw that too.
5. Call `remember` with the depth of the whole picture.

A thing is left out only when it is certain to be hidden, so nothing pops in late. After a camera cut, start with a new `past`.

`reasons` holds one entry for each thing: `Outside`, `Hidden`, `Seen` or `New`. `Steps` turns each saving on or off.

## Check it

The **One draw list** row in the [shared suite](benchmarks.md) runs the example. In an exported SDK:

```sh
blood run boroughcheck.main --release
```

100,000 things in the street, at 320 × 180:

| Savings | Draws | Triangles | Choose | Draw |
| --- | ---: | ---: | ---: | ---: |
| All | 85 | 23,936 | 3.3 ms | 2.8 ms |
| Without leaving out what is outside | 113 | 1,152,056 | 14.5 ms | 46.5 ms |
| Without leaving out what is hidden | 72 | 660,151 | 18.5 ms | 49.6 ms |
| Without simpler meshes | 62 | 237,410 | 3.4 ms | 14.5 ms |
| Without leaving out what faces away | 114 | 39,068 | 3.0 ms | 5.0 ms |
| Without drawing equal things together | 6,252 | 23,936 | 2.7 ms | 2.9 ms |
| None | 660,000 | 14,448,920 | 17.3 ms | 801 ms |

| All savings against none | Things | Triangles | Choose and draw |
| --- | ---: | ---: | ---: |
| Street | 1,000 | 3,323 of 143,872 | 1.8 ms instead of 11.5 ms |
| Hill | 1,000 | 9,542 of 143,872 | 2.3 ms instead of 12.1 ms |
| Street | 100,000 | 23,936 of 14,448,920 | 6.1 ms instead of 818 ms |
| Hill | 100,000 | 711,556 of 14,448,920 | 79.9 ms instead of 877 ms |

| Measured | Result |
| --- | ---: |
| Pixels whose color, thing or depth differs from drawing every thing with the same meshes | 0 in 60 frames and 28 pictures |
| Things that show although their reason says outside or hidden, 60 frames | 0 |
| Pixels that show another thing because of simpler meshes, most | 4.8% |
| Memory for 1,000 and 100,000 things | 0.2 and 10.7 MB |

Times are single measurements from one core of a shared Linux x86-64 virtual machine, with the CPU renderer. That renderer gains nothing from fewer draws, unlike graphics hardware.

## Limits

- The Metal renderer does not use this yet. Selection on the GPU, indirect draws and GPU time are open.
- From the hill almost everything shows, so testing for hidden things costs more than it saves. Turn it off for such views.
- Things stand upright and turn around the vertical axis only.
- The world is built once. Moving things need a new `world`, or their own small one.
- Simpler meshes switch at once, without a blend.
