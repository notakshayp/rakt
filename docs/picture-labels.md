# Labels and PNG files for pictures

[Module](../engine/pixels_picture.blood) · [Example](../examples/consumer/platecheck/main.blood) · [Check](../bench/plates.blood)

`rakt.pixels` can write its small letters on a `rakt.ui.Picture` of any size and save that picture as a PNG. Games no longer need a spare 320 × 180 canvas for a label, or their own code to pack the rows.

![Four sizes of letters, digits, and words cut off at each edge](evidence/picture-labels.png)

## Use

```text
let sign = rakt.ui.Picture {width:600,height:220,rgb:Vec.filled<u32>(132000,0x1b222c)}
if !rakt.pixels.label_picture(mut sign,30,24,"PIER 3",4,0xe8dfc8) { return .None }
let file = rakt.pixels.png_picture(sign) ?? return .None
```

| Call | Result |
| --- | --- |
| `label_picture(mut p,x,y,text,scale,color)` | `true`, or `false` with the picture unchanged |
| `png_picture(p)` | The file, or `None` |

- **`x` and `y` are the top left corner of the first letter.** They count right and down, because a picture keeps its top row first. This differs from `label` on a `Canvas`, which counts up from the bottom.
- A letter is 3 × 5 squares of `scale` pixels. The next one starts 4 squares further on.
- Text is cut off at every edge. Text wholly outside draws nothing and still gives `true`.
- `false` or `None` means that a side is zero, the size does not match the number of pixels, or the scale is not from 1 to 2^60. A PNG also needs sides of at most 16,384, which is the most that `rakt.assets.png_pixels` reads.
- The file holds the lowest 24 bits of each pixel, as red, green and blue.

The old calls on a `Canvas` work as before. The [service room](service-room.md) uses both new calls, and its two pictures stayed the same byte for byte.

## Check it

The **Labels and PNG for pictures** row in the [shared suite](benchmarks.md) runs the example. In an exported SDK:

```sh
blood run platecheck.main --release
```

| Check | Result |
| --- | --- |
| Labels against the same crop of the fixed canvas, on plates of 37 × 19, 23 × 9, 7 × 31 and 1 × 1 | 17,676 the same, 0 different |
| Of those, cut by an edge or wholly outside | 13,798 and 3,488 |
| Files read back and compared pixel by pixel, 1 × 1 to 640 × 360 | 6 of 6 |
| Wrong sizes and scales refused | 21 of 21 |

| Middle time | 320 × 180 | 640 × 360 | 1280 × 720 |
| --- | ---: | ---: | ---: |
| Six labels that grow with the picture | 5.9 µs | 16 µs | 54 µs |
| Memory allocated to draw them | 0 | 0 | 0 |
| PNG of a flat picture with those labels | 0.74 ms | 2.6 ms | 9.1 ms |
| The PNG file | 1.6 kB | 3.6 kB | 9.0 kB |
| Temporary rows, freed after packing | 173 kB | 692 kB | 2.77 MB |
| All memory allocated for one PNG, with the rows and the file | 1.1 MB | 2.0 MB | 5.1 MB |

Times are from one core of a shared Linux x86-64 virtual machine. A detailed picture takes longer to pack than a flat one. The total counts every allocation, also those freed on the way, so it is not the peak. The peak was not measured.

## Limits

- Capital letters, digits and `/ . , - ? !`. Anything else leaves a gap. Use [`rakt.fonts`](menus.md) for real text.
- One color, without smoothing or a background.
- PNG has 8 bits for each of three colors. There is no alpha and no color profile.
