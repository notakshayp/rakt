# Close-up characters

[Code](../engine/closeup.blood) · [Character](../examples/consumer/prism/bust.blood) · [Example](../examples/consumer/prism/portrait.blood) · [Check](../bench/portrait.blood)

`rakt.closeup` shades skin, eyes, hair and fabric for faces seen from near, and lets hair swing. This is the CPU reference that the Metal renderer will follow. The character is original and made in code.

![A character in sunlight and by a lamp, one eye from near, and hair at rest and in motion](evidence/portrait.png)

Each of the first three pictures shows plain shading on the left and `rakt.closeup` on the right. The last one shows the hair at rest and while the head shakes.

## Use it

- **Skin:** `skin` makes a table from the distance that light travels below the surface. `glow` replaces the usual cosine. It needs the bend of the surface, and more light spreads on a nose than on a cheek. `shines` lets light through thin places, such as ears. `oil` adds the shine.
- **Eyes:** `see` returns what a ray meets. It bends at the clear front, so the iris lies inside the eye.
- **Hair:** `hair` handles light that goes off, through and back out of a strand. `hair_soft` adds light that bounces between strands. `shows` decides which pixels of a half-clear edge to draw. The answer sticks to the hair, so edges do not crawl.
- **Motion:** make `locks` from guide hairs and call `swing` 120 times a second. Draw many hairs from each guide.
- **Fabric:** `fuzz` adds the soft edge of wool or velvet. Take `fuzz_whole` away from the cloth below.

`plan` turns each part on or off by the height of the head on the screen.

## Check it

The **Close-up characters** row in the [shared suite](benchmarks.md) runs the example. In an exported SDK:

```sh
blood run portraitcheck.main --release
```

| Mean difference from exact sums, of the mean light | Plain | `glow` |
| --- | ---: | ---: |
| Balls of 6 to 100 mm | 7.8% | 0.2% |
| Round bars of 6 to 100 mm | 6.4% | 3.4% |

| Measured | Result |
| --- | ---: |
| Light that white hair returns from an even white sky | 100% |
| Most light that fabric fibres return | 64% |
| Share of an edge that is drawn, largest error | 0.011 |
| Edge pixels that change in a frame while the view creeps | 0.08% |
| The same with noise that sticks to the screen | 42% |
| Largest stretch of a hair while the head shakes | 0 |
| Hair inside the body | 0 mm |
| One step for 260 guides, p95 | 0.7 ms |
| Making the skin table once | 0.25 s |

| Height of the head | Features | Hairs | Plain body | Body with features | Hair |
| ---: | --- | ---: | ---: | ---: | ---: |
| 238 px | All | 9,523 | 532 ms | 1,775 ms | 117 ms |
| 71 px | All but eyes | 2,857 | 49 ms | 161 ms | 14 ms |
| 19 px | None | 761 | 3.6 ms | 3.6 ms | 1.6 ms |

The body has no triangles here: each pixel searches for its surface, which takes most of the time. Times are from one core of a shared Linux x86-64 virtual machine.

## Limits

- The Metal renderer does not use this yet. GPU time is not measured.
- The table knows only the bend of the surface. Light does not spread across a sharp shadow edge there, so the example softens its red part instead.
- The shoulders turn with the head when the hair looks for them.
- Hairs do not push each other apart.
- Eyelashes are painted, and the eyes have no tear line.
