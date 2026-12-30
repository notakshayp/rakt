# Light profiles of real lamps

[Code](../engine/profile.blood) · [Example](../examples/consumer/iescheck/main.blood) · [Check](../bench/ies.blood)

Makers of lamps publish an IES file for most products. It holds the candela measured in each direction. `rakt.profile` reads such a file, so a lamp throws its real shape on a wall.

Four lamps of 806 lm, 15 cm in front of a white wall: a bare lamp, an even table, one that leans to the right, and one that throws nearly all its light there.

![A wall lit by a bare lamp and by three light profiles](evidence/light-profiles-wall.png)

The three files behind these pictures are made up. No maker's data is in this repository. Ask before you ship a file from a maker with your game.

## Use

1. Read the bytes of the file with `read`. Keep the `Profile`.
2. Give the lamp of `rakt.lamps` a color with a brightness of one candela, and leave its cone open.
3. At each place, multiply the light by `candela` towards that place.

```blood
let raw = std.sys.Fs.read("wall.ies") ?? return .None
let profile = rakt.profile.read(raw.view_of()) ?? return .None
let lamp = rakt.lamps.Lamp {id:1,place:place,reach:60.0,power:rakt.units.tint(warm,gain) ?? return .None}

let (k,to) = rakt.lamps.incoming(lamp,at)
// `to` points at the lamp. The profile asks for the way from the lamp.
let candela = rakt.profile.candela(profile,lamp.way,side,rakt.motion.scale(to,-1.0)) ?? return .None
let lux = candela*k*std.f64.max(0.0,rakt.spatial.dot(to,normal))
```

`tint` and `gain` are in [light in real units](light-units.md). The light on the wall is `lamp.power` × `lux`.

| Call | Gives |
| --- | --- |
| `read(bytes)` | a `Profile`, or a `Fault` with a `code` and a `line` |
| `candela(profile,way,side,to)` | candela in the direction `to` |
| `lumens(profile)` | all the light that leaves the lamp |
| `peak(profile)` | the most candela in any direction |
| `rated(profile)` | the lumen of the bare lamps inside, or `None` if the file gives none |

To make the lamp shine with other lumen, multiply by the lumen you want and divide by `lumens`. `rated` is larger than `lumens` where the fitting swallows light.

## How a lamp is turned

- `way` points where the lamp was straight down when it was measured. The `way` of a `Lamp` is down by default.
- `side` points to 0 degrees around. It need not be exactly across.
- 90 degrees is a quarter turn **counterclockwise, seen from above**. With `way` down and `side` along x in a room where y is up, 90 degrees points to minus z.

The text of the standard was not read for this, so the direction is not confirmed at its source. It follows two sources that anyone can open:

- Radiance, whose `ies2rad` reads these files. Its [`source.cal`](https://github.com/LBNL-ETA/Radiance/blob/master/src/cv/source.cal) measures the angle from positive x towards positive y, with the lamp pointing to minus z. A comment in `ies2rad.c` says the opposite of what that code does.
- AGi32. Its [help](https://docs.agi32.com/PhotometricToolbox/Content/Convert_Tool/Modify_Luminaire_Test_Position.htm) names the system "Counterclockwise from East", in a plan view that looks down on the lamp.

It matters only for lopsided lamps. If one looks mirrored next to its data sheet, its file may have been written the other way round.

## What is read

LM-63 files of 1986, 1991, 1995, 2002 and 2019 with type C angles and `TILT=NONE`. That is the common form for room and street lamps.

- Planes may cover the full circle, a half, a quarter, 90 to 270 degrees, or be a single one for a lamp that is even all round. The rest mirrors them. A full circle may leave out its plane at 360 degrees.
- The planes at 0 and 360 degrees are one. Where a file gives two readings for it, both are joined, each counting by the gap to the plane on its side. So the light does not jump there and the lumen stay the same.
- Between angles, candela run in straight lines over degrees. Outside the measured angles there is no light.
- Candela are multiplied by the multiplier and the ballast factor. A third factor counts only where the first line starts with `IESNA91` or does not start with `IES`. Later files use that place for other things.
- Numbers may be split over lines as they come, with spaces, tabs or commas, and with any kind of line end.
- A last line `END` and a Ctrl-Z are skipped. Any other text behind the numbers is refused, since an old file may hold several lamps.

A file is refused with one of these codes. The line is 0 where the whole file is meant.

| Code | Cause |
| --- | --- |
| `size` | empty, or more than 4 MiB |
| `tilt` | no `TILT=NONE` line. A lamp that depends on its tilt is not supported, and a file named there is never opened |
| `number` | something that is not a plain finite number, such as `nan`, `1e999` or a word |
| `count` | too few or too many numbers, more than 721 angles one way, or more than 262,144 values |
| `header` | impossible lamps, lumen, factors, units or watts |
| `type` | angles of type A or B |
| `angles` | angles that do not rise, or do not cover a known part of the circle |
| `seam` | the plane at 360 degrees differs from the one at 0 by more than 5% of the peak |
| `candela` | a negative value, more than 1,000,000,000 candela, or no light at all |

Counts are checked against the limits and the length of the file before any memory is reserved.

## Check it

The **Light profiles of real lamps** row in the [shared suite](benchmarks.md) runs the example. In an exported SDK:

```sh
blood run iescheck.main --release
```

| Claim | Target | Result | With a planted mistake |
| --- | ---: | ---: | --- |
| Candela at each measured angle of four made-up lamps | 1e-12 of the peak | 2e-16 | |
| Between the angles, 4,000 directions each, against the whole table added up | 1e-9 of the peak | 5e-16 | nearest entry: 225 for 220 |
| Two sums of candela over 1,000 directions around a tilted lamp, against Python | 1e-9 | 2e-16 | left and right swapped: 21% off |
| Lumen of the four, against Python | 1e-9 | 2e-16 | |
| The same from 1,000,000 directions | 0.5% | below 0.0001% | plain mean of the table: 2 to 25% off |
| One lamp with full, half and quarter planes | 1e-12 of the peak | 2e-16 | gap at 360 degrees left open: 1.7% off |
| Both sides of a seam where the file reads 100 and 104 cd, and its lumen | 102, 102 and 631.4601 within 1e-9 | 102, 102 and 631.4601, within 1e-12 | readings kept apart: 104 and 100 |
| Third factor of 1.1 | counts in 1986 and 1991 only | so it is | |
| Cosine table against a disc of 1 mm in `rakt.panels` | 0.01% | 0.0003% | |
| 1,000 cd cosine lamp, 2.5 m up and 1.5 m aside | 86.505 lx | 86.505 lx | same all round: 100.88 lx, upside down: 0 |
| Broken files refused with the right code | all 51 | 51 | |
| The same lamp written in other ways | all 12 | 12 | |
| Cut at each of 275 places | only without its last line end | so it is | |
| 10,000 changed bytes and 1,176 changed numbers | no crash, no unsound light | 0 | |
| 1, 32 and 256 lamps, places with light from profiles and from bare lamps | above 10% each | 100% | only the light of the profiles lost: 0% and 100% |
| Memory for a short file that promises 262,144 values | at most 4 KiB | 0 | |
| Pixels in the picture file, against the same wall worked out another way | all within 1 of 255 | all 157,696 | the wall beside it: most of them differ. A file with one row too few, or a see-through pixel: refused |

Sound means: candela in 55 directions lie between zero and the peak, and the lumen between zero and 4π times the peak.

Times on one core of a busy, shared Linux x86-64 virtual machine, in ten runs:

| | Time |
| --- | ---: |
| Read 37 × 73 values | 0.17 to 0.26 ms |
| One lookup | 0.2 to 0.25 µs |
| 1 lamp at one place, with and without a profile | 0.16 to 0.2 µs, 0.04 µs |
| 32 lamps | 6.2 to 7.6 µs, 1 to 1.3 µs |
| 256 lamps | 50 to 62 µs, 8 to 10 µs |

Two loops time a lookup and must agree within a factor of 3. The ten runs gave 0.8 to 1.1. A lookup reserves no memory. It costs several times as much as a plain lamp, so give profiles to the lamps whose shape is seen.

Outside this repository, 62 different files were read as well, most of them from makers. Lumen and candela match Python within 1e-13, except next to straight down and up, where rounding leaves up to 2e-7 of the peak. The files hold single planes, quarters, halves, full circles with and without a plane at 360 degrees, and one runs from 90 to 270. None shines only upwards: a made-up lamp stands in for that form. Two files showed that `END` must be skipped and that the plane at 360 degrees can be 2.1% off. This was before the two readings at a seam were joined, which changes only files whose readings differ there.

## Limits

- A damaged file can still look like a good one. If the last number is cut from `600` to `60`, or a digit changes, no reader can tell.
- A profile describes light from a single point. Near a large lamp the real shape differs. The size in the file is not used.
- `rakt.lamps` adds 0.01 to the squared distance. 15 cm from a wall, as in the picture, that takes 31% of the light at the nearest place.
- A soft cone and a profile on the same lamp multiply. Leave the cone open.
- No EULUMDAT files, no type A or B, no tilt tables.
- The renderer does not use profiles by itself yet. This is the CPU part.
- Checked on Linux x86-64 only.
