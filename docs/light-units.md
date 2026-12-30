# Light in real units

[Units](../engine/units.blood) · [Example](../examples/consumer/luxcheck/main.blood) · [Check](../bench/units.blood)

`rakt.units` turns the lumen on a package into the power of a lamp, and camera settings into a factor for the picture. Lamps then stand in the right proportion to each other, to a sun given in lux and to a visible bulb.

The same room, each lamp alone, with the camera at EV100 5: a bulb of 806 lm, a ceiling panel of 3,600 lm and a spot of 400 lm.

![The room lit by a bulb, a ceiling panel and a spot](evidence/light-units-lamps.png)

All three together: at EV100 5, at EV100 8, and with the automatic eye of `rakt.exposure`.

![The room with a bright, a darker and an automatic camera](evidence/light-units-camera.png)

These pictures have no shadows and no bounced light. The card on the wall is an 18% gray.

## Use

1. Build the scene in metres.
2. Turn lumen into candela: `point`, `cone`, `flat` or `tube`.
3. Choose an exposure value and multiply the candela by its `gain`.
4. Give it a color with `tint`. Use the result as the power of the lamp.

A warm spot of 400 lm, full to 18° and dark from 30°, for a camera at f/2.8, 1/60 s and ISO 800:

```blood
let full = std.f64.cos(18.0*3.141592653589793/180.0)
let last = std.f64.cos(30.0*3.141592653589793/180.0)
let candela = rakt.units.cone(400.0,full,last) ?? return .None
let gain = rakt.units.gain(rakt.units.ev100(2.8,1.0/60.0,800.0) ?? return .None) ?? return .None
let warm = rakt.spatial.v(1.0,0.78,0.52)
let lamp = rakt.lamps.Lamp {id:1,place:rakt.spatial.v(0.0,2.4,0.0),reach:20.0,full:full,last:last,
    power:rakt.units.tint(warm,candela*gain) ?? return .None}
```

`tint` takes **linear** color. A color picker gives sRGB codes. Convert each part first: `((c+0.055)/1.055)^2.4`, or `c/12.92` up to 0.04045, with `c` from 0 to 1.

`gain` belongs on **every** light in the picture: lamps, sun, sky, ambient light and glowing surfaces. One without it is thousands of times too bright in daylight.

| Lamp | Call | Candela |
| --- | --- | --- |
| Point or ball | `point(lumen)` | lumen / 4π |
| Spot | `cone(lumen,full,last)` | lumen / (π (2 − full − last)) |
| Rectangle or disc, one side | `flat(lumen)` | lumen / π |
| Tube with dark ends | `tube(lumen)` | lumen / π² |
| Sun | none | give it the lux on a surface that faces it |

A `rakt.lamps.Lamp` holds the candela as `power` and the cosines of the cone as `full` and `last`. A `rakt.lighting.Light` with an `origin` holds them as `radiance`, `inner` and `outer`. With `rakt.panels`, multiply `incoming` by the candela.

The cone formula is exact for the soft edge of this engine. A narrower cone is brighter, as with a real reflector. If a maker gives candela, use that number as it is.

`None` means that something was wrong: a number that is not finite, negative or above 1,000,000,000 lumen, a cone that is turned round, closed or shines all round, a black color, camera settings outside those of real cameras, or an exposure value outside -16 to 24.

## What the numbers mean

In metres, `rakt.lamps`, `rakt.lighting` and `rakt.panels` already work in these units.

| Number | Unit |
| --- | --- |
| candela × `rakt.panels.incoming` | lux |
| candela × `rakt.lamps.incoming` × cosine at the surface | lux |
| `color` of `rakt.lighting.incident` × cosine at the surface | lux |
| candela / `rakt.panels.area` | nits (candela per square metre) of the lamp itself |
| color × lux / **π** | nits of a matte surface |

Do not forget the **π**. Without it, lit walls are 1.65 stops too bright next to a visible lamp, a sky or a screen. `rakt.finish.light`, `rakt.surface.shade` and `rakt.bounce.direct` divide lamp light by it. A loop that multiplies color by light must do it itself.

Full sun is 100,000 lux, and some calls return `None` for that much. `rakt.finish.light` and `rakt.surface.shade` take light up to 65,504, and `rakt.lighting` takes a `radiance` up to 1,000,000. With `gain` in the power first, as above, the numbers stay small.

## The camera

- `ev100(aperture,seconds,iso)` is log2(aperture² / seconds × 100 / ISO).
- `metered(nits)` is log2(8 × nits), what a meter chooses for that mean brightness.
- `gain(ev100)` is 1 / (1.2 × 2^EV100). A metered scene lands at 1/9.6, or 0.104, in linear light.

These are the formulas of Lagarde and de Rousiers, *Moving Frostbite to physically based rendering*, 2014.

`rakt.exposure` works on a picture in nits too, but counts from another zero and shows what it meters as 0.18:

- EV100 = its `ev` + 0.526069, which is log2(1.44). If the picture already holds `gain`, also subtract log2(`gain`).
- For the same picture as `gain`, set `compensation` to -0.789103, which is -log2(1.728).
- Its default eye stops at 23 nits, and a lit office is brighter. For a picture in nits use `Eye {low:-5.0,high:16.0}`.

## Everyday values

| | Given | Candela | Lux | Lit thing | Nits | EV100 |
| --- | --- | ---: | ---: | --- | ---: | ---: |
| Bulb, 2 m from a wall | 806 lm | 64.1 | 16.0 | 0.8 | 4.08 | 5.03 |
| Spot, 1.5 m over a table, full to 18°, last at 30° | 400 lm | 696 | 309 | 0.5 | 49.2 | 8.62 |
| Tube, 1.2 m × 26 mm, 2 m over the floor | 3,350 lm | 339 | 80.5 | 0.3 | 7.69 | 5.94 |
| Ceiling panel, 0.6 × 0.6 m, 1.5 m over paper | 3,600 lm | 1,146 | 484 | 0.8 | 123 | 9.94 |
| Sun on a gray card | 100,000 lx | | 100,000 | 0.18 | 5,730 | 15.5 |

## Check it

The **Light in real units** row in the [shared suite](benchmarks.md) runs the example. In an exported SDK:

```sh
blood run luxcheck.main --release
```

| Claim | Target | Result | With a planted mistake |
| --- | ---: | ---: | --- |
| 800 lm as point, flat, tube and cone, against closed forms | 1e-9 | 0 | 75% off with 4π for a flat light |
| Four soft cones, against an integral of the edge | 1e-6 | 4e-16 | 32 to 50% off with a hard edge |
| All the light around seven lamps of 800 lm, 4,000 places | 0.5% | 0.011% | 21 to 300% off with the factor of another lamp, a hard edge, or the area divided out twice |
| Lux, nits, EV100 and gain of the five cases above | 0.1% | 0.038% | 1.65 stops off without π |
| A spot of `rakt.lighting` on a surface of `rakt.surface`, in nits | 1e-6 | 6e-8 | 3 times too bright without π |
| Exposure formulas | 1e-12 | below it | |
| The same through `rakt.exposure`, in stops | 1e-9 | 1e-15 | 0.53 stops off without the step |
| Twice the lumen on the meter | 1 ± 0.34 EV | 1.00 | 0 when the camera follows |
| One EV100 more is exactly half, three more an eighth | all 34,048 pixels | all | 0 with the same exposure |
| Card, spot and soft edge in the room, each lamp in nits | 0.1% | 2e-6% | 50% off with half the lumen |
| The PNG files at these places, in display codes | 1 | 0 | 32 to 125 off against the next picture |
| A metered 18% card, in linear light | 1/9.6 within 1e-9 | 1e-16 | 0.033 without π |
| The same card with the automatic eye | 0.18 within 1e-9 | 1e-16 | |
| Wrong inputs refused | all 68 | 68 | |

The largest error of the five cases is the tube, which the check builds from 64 flat strips.

Setting the power of 1, 32 and 256 lamps from their lumen took about 7 to 14 ns, 0.25 to 0.5 µs and 1.9 to 3.7 µs on a shared Linux x86-64 virtual machine. It is done once for each lamp.

## Limits

- Do not mix free numbers and real units in one picture. The sun and sky of `rakt.atmosphere` are free numbers: the sun at noon is about 2.46, and a bulb of 806 lm outshines that within 5 m. Scale them first, or leave them out.
- Light fades towards `reach`, which takes some of the lux away. In `rakt.lamps` and `rakt.panels` the loss stays below 1% within about a quarter of the reach and is 12% at half of it. In `rakt.lighting` it stays below 1% only within 7% of the range and is 44% at half of it. Choose a long reach where the lux matters. It has a price: `rakt.lamps.sort` then lists more lamps in each box of the view, which costs time for each pixel. A box holds 64, and any more are left out and counted in `spilled`.
- `rakt.lamps` adds 0.01 to the squared distance. That makes the bulb's 16.03 lx at 2 m into 15.99, and takes 1% at 1 m.
- `rakt.panels` has no tube yet.
- Lumen say nothing about color. There is no color temperature.
- Lamps of a glTF file are documented as candela, but nothing turns them into a `Lamp` for you.
- Checked on Linux x86-64 only.
