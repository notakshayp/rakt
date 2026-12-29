# Sun, moon and stars

[Sky](../engine/heavens.blood) · [Tests](../engine/heavens_tests.blood) · [Example](../examples/consumer/heavencheck/main.blood) · [Check](../bench/heavens.blood)

`rakt.heavens` tells where the sun, the moon and the stars stand for a date, a time and a place on the earth. It covers the years 1900 to 2100.

![Orion, Sirius and a nearly half moon above dark hills](evidence/night-sky.png)

Seville on 23 February 2026 at 20:30 UTC, looking south-west with north behind you. The example draws the moon eight times as wide as it really is, so that its lit side shows.

## Use it

```blood
let sky = rakt.heavens.sky(.{year:2026,month:2,day:23,hour:20,minute:30},.{latitude:37.3891,longitude:-5.9845}) ?? return .None
let sirius = rakt.heavens.star(.{right_ascension:101.287155,declination:-16.716116,drift_east:-546.0,drift_north:-1223.1},sky.years) ?? return .None
let direction = rakt.heavens.turn(sky.stars,sirius)
```

1. **+X is east, +Y is up and +Z is north**, like the wind of [rakt.atmosphere](atmosphere.md). All directions are unit vectors from the eye toward the body. A `rakt.lighting.Light` needs the opposite direction. `moon_km` is the distance from the place to the middle of the moon.
2. `moon_lit` is the lit share of the disc from 0 to 1. `moon_side` points across the sky from the middle of the moon to its lit side. When the moon is exactly in line with the sun, any direction across the sky is returned.
3. `sky.stars` turns fixed star directions into the local sky. Compute it once and use it for every star. `star` makes a direction from a catalogue place for 2000.0 and its drift in thousandths of an arcsecond per year. For your own star vectors, +X is the March equinox of 2000, +Y the north pole of the sky and +Z right ascension 6 h. Catalogues often put the pole on the third axis: swap y and z of their vectors.
4. Times are UTC and longitude is positive to the east. At a pole, +Z follows the longitude you give.

`sky` returns nothing for dates and times that do not exist, places off the globe, years out of range and numbers that are not finite. It also refuses the 60th second of a leap second. `star` refuses numbers out of range.

## What is included

| Included | Left out |
| --- | --- |
| The moon's shift for a place on the ground, up to 1.03° | Bending of light by the air (refraction), about 0.5° at the horizon |
| Flattened earth (WGS84) at sea level | Height above the sea |
| Slow turning and nodding of the earth's axis | The yearly 0.006° swing of the stars (aberration) |
| Drift of the stars | Distance of the stars |

The formulas come from Jean Meeus, *Astronomical Algorithms*, second edition, chapters 7, 11, 12, 21, 22, 25, 47 and 48. The moon uses the 34 largest terms in longitude, 19 in latitude and the largest corrections. It leaves out the slow fading of terms with the sun's angle, below 0.001°. The clock correction uses the polynomials by Espenak and Meeus, NASA/TP-2006-214141.

## Check it

The **Sun, moon and stars** row in the [shared suite](benchmarks.md) compares 26 dates and places with values from Skyfield 1.55 and the JPL ephemeris DE440s. They include both hemispheres, both poles, new, half and full moons, leap days, the date line and both ends of the range. In an exported SDK:

```sh
blood run heavencheck.main --release
```

The first five targets were set before the first measurement. The last two bounds were added after it, to notice small mistakes.

| Difference from Skyfield | Target | Worst | Mean |
| --- | ---: | ---: | ---: |
| Sun | 0.02° | 0.0064° | 0.0029° |
| Moon | 0.05° | 0.0200° | 0.0058° |
| 47 stars | 0.02° | 0.0078° | 0.0046° |
| Lit share of the moon | 0.002 | 0.0002 | |
| Lit side, for moons 1% to 99% lit | 1° | 0.024° | |
| Eight stars without aberration, clock read as UT1 | 0.001° | 0.0001° | |
| Distance of the moon | 20 km | 15 km | |

| Cost | Time |
| --- | ---: |
| A whole sky | 2.3 µs |
| One star, with its drift | 0.12 µs |

Times are medians from one core of a shared Linux x86-64 virtual machine. The moon is about 0.5° wide.

A separate run outside the repository compared 3,000 random times and places over the whole range, with three stars each. The worst errors were 0.0114° for the sun, 0.0260° for the moon and 0.0085° for the stars, and 32 km for the distance of the moon. That is a sample, not a limit.

The unit tests also repeat worked examples from the book for the calendar, sidereal time, sun, moon, precession, nodding axis and flattened ground, and compare the moon with DE440s at 40 random times.

### Where the numbers come from

- `reference.json` was made by a script outside the repository. It calls Skyfield's `wgs84.latlon`, `observe`, `apparent` and `altaz` without pressure, so there is no refraction. The distance of the moon is the plain distance at that moment, without the time light needs.
- Star places, drifts and visual magnitudes come from [Wikidata](https://www.wikidata.org), read by Hipparcos number on 29 December 2026. Wikidata publishes its data under [CC0](https://creativecommons.org/publicdomain/zero/1.0/).
- Skyfield reads dates from 1972 to 2026 as UTC. For other years the reference uses UT1, the time of the turning earth, because UTC did not exist in its present form or its leap seconds are unknown.

## Limits

- The noon sun of `rakt.atmosphere` leans toward +Z. Here +Z is north, so north of the tropics the noon sun leans toward -Z. A game that swaps one sun for the other will see its shadows turn around.
- The clock is taken as UT1. While leap seconds are kept, UTC stays within 0.9 s of it, which is 0.004°.
- Nobody knows how the earth will slow down until 2100. The two forecasts used here differ by about 106 s then, which moves the moon by about 0.016°.
- Planets, eclipses, sky colors, and a link to the lights and the clock of `rakt.atmosphere` are not part of this module.
- Repeated calls give identical results on one machine. Other systems may differ in the last digits, because they bring their own sine and cosine.
