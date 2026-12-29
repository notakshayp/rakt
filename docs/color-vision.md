# Signal colors and color blindness

[Module](../engine/hue.blood) · [Example](../examples/consumer/huecheck/main.blood) · [Check](../bench/hue.blood)

`rakt.hue` shows roughly how a picture looks with one of three kinds of color blindness. It also finds signal colors that become hard to tell apart, and offers a checked set for each kind. It runs on the CPU and needs no device.

![The same harbor in twelve views, three rows of four](evidence/color-vision.png)

The rows are protanopia, deuteranopia and tritanopia. In each row, from left to right: ordinary colors, the same view as simulated, the suggested colors, and those as simulated. In the first two rows the red and green buoys merge. In the third, green and blue do.

**This cannot prove that nothing depends on color alone.** It only measures how far apart the listed colors are. Give each signal a shape, a word or a sound as well.

## Use it

```blood
let found = rakt.hue.check([
    .{name:"danger",color:0xd9483b},
    .{name:"safe",color:0x5f7d3d},
    .{name:"ground",color:0x1b222c},
])
```

| Need | Call |
| --- | --- |
| One color as seen | `see(color,kind)` |
| A whole picture as seen, at the same size | `view(picture,kind)` |
| Pairs that are too close | `check(signals)` |
| A ready-made set: danger, caution, safe and hint | `suggest(kind)` |
| The distance between two colors | `distance(a,b)` |

Each clash names both signals, the kind, the normal distance and the distance as seen. A pair that is already too close in normal vision is listed once, without a kind. List your background as a signal to check against it as well.

Colors are `0xRRGGBB`. `check` takes 2 to 32 signals with different names of 1 to 64 bytes, and otherwise answers `count`, `name` or `color`. `view` refuses a picture with an empty side, a side above 4096, the wrong number of pixels or a pixel above `0xffffff`.

## Method

- **Simulation:** Brettel, Viénot and Mollon, [Computerized simulation of color appearance for dichromats](https://doi.org/10.1364/JOSAA.14.002647), 1997. It works in linear light with the Smith and Pokorny 1975 cones, CIE 1931 values at the four anchor wavelengths and sRGB white as the neutral color. Results outside sRGB are clipped.
- **Distance:** CIEDE2000, as written by Sharma, Wu and Dalal, [The CIEDE2000 color-difference formula](https://doi.org/10.1002/col.20070), 2005.
- **Limit:** a pair needs a distance of 15. This is a design choice for small markers seen at a glance, not a medical threshold. CIEDE2000 was made for small differences, so read larger values as a ranking.

The simulation models a fully missing cone type for an average viewer on an sRGB screen. Real vision varies, and many people have a milder form. Ask players too.

## Check it

The **Color vision** row in the [shared suite](benchmarks.md) runs the example. In an exported SDK:

```sh
blood run huecheck.main --release
```

It writes twelve captures and the sheet above to `huecheck-results`.

| Compared with | Result |
| --- | --- |
| DaltonLens-Python 0.1.5, `Simulator_Brettel1997` | 125 colors in three views, all equal |
| colour-science 0.4.6, `delta_E_CIE2000` | 125 pairs within 0.00001 |

| Smallest distance between two signals | Protanopia | Deuteranopia | Tritanopia |
| --- | ---: | ---: | ---: |
| Ordinary colors, as seen | 8.8 | 8.9 | 10.9 |
| Suggested set for that kind, as seen | 32.6 | 27.4 | 26.5 |

The suggested sets were also checked on six dark backgrounds, from black to dark brown. Against `0x1b222c`, every suggested color has a contrast of at least 3 in all four views. The lowest is 3.1, for danger as seen with protanopia. The deuteranopia and tritanopia sets have a smaller distance than darker reds would give, in exchange for a warning color that stays visible. On another background, run `check` with it.

The colors are every mix of the channel values 0, 64, 128, 192 and 255, with blue changing fastest. Color `i` is compared with color `(i*36+11)%125`. The [reference values](../examples/consumer/huecheck/reference.json) came from a script outside this repository. DaltonLens shortens channel values when it writes a picture, so its linear result was rounded to the nearest value instead. Its sRGB matrix has fewer digits than the engine's. Over all 16,777,216 colors that moves a result by one level in up to 6,175 colors a kind, none of them in this grid.
