# Checking ground inputs from a game

This part of [#213](https://github.com/notakshayp/rakt/issues/213) covers
the eleven public calls in [ground_rings.blood](../engine/ground_rings.blood).
The existing 64 CPU canvas and view rounds stay in the suite.

## Budget set before implementation

Use seed 213 and 256 deterministic rounds. In each round call all eleven
functions on bad inputs and compare a repaired, valid case with a separate
calculation. The first performance target is a MacBook Air. Allow no heap
allocations in vertex placement, repeated height lookup or surface queries.
The target for each of those three loops is under 1% overhead against the
same workload on the parent revision. Record 64 batches of 4,096 calls
per loop in release mode. Run twelve paired comparisons, alternating which
revision starts. Time only valid calls. Keep the checks, independent control,
asset construction, pictures and device work outside the measurements.

- Keep the existing grid alignment and limits of 4,096 cells per edge
  and twelve levels. Cap a single generated index list at 128 MiB. Check
  the exact cost before allocation. The Alpine example needs 6,144,000 B.
- A repeating tile has a power-of-two side of 1–4,096. Request 1–13 levels,
  stopping at the existing last useful level. The complete list of height
  samples takes less than 171 MiB even at the largest size.
- A sample must use finite coordinates, spacing and detail level. Stay
  within 2⁵² lattice steps so integer cells can be distinguished in double
  precision. Check the requested levels before reading their samples.

Use the median of the twelve paired ratios of new to old batch p50 as
the primary measurement. Also report the third and tenth sorted ratios.
Mark a result below budget only if both the median and tenth ratio are
below 1.01. A result crossing that boundary needs further work or another
isolated measurement. Do not infer hardware acceptance from a different
processor.

## Gull Point

| Missing levels | Same tile rebuilt |
| --- | --- |
| ![A smooth path and rounded islands after a game removes the levels](evidence/ground-fallback.png) | ![The headland, path and distant cliffs with height detail restored](evidence/ground-restored.png) |

The [game](../examples/consumer/groundcheck) builds a repeating 512 × 512
height field with five levels. It first draws the original, removes the
levels through the public field, then rebuilds the tile. The middle image
uses zero height detail. The ground beneath it still comes from the
game's headland and islands. Compare the trail by the fence and the
silhouette on the left.

Each image uses the same eye, projection and light. The game supplies
the coastline, plants and buildings. It draws indices and vertices from
four rings of 192 cells per edge. It places the lighthouse, cottage,
posts and grass with `ring_surface`, using the same height and outer
surface functions. The software renderer samples at 1920 × 1080 and
resolves to 1280 × 720. This is an offline CPU test. No graphics device,
frame rate or device timing is involved.

The first and last images must match at every pixel. The
[shared row](../bench/ground_inputs.blood) also decodes both saved PNGs,
checks their sizes and independently counts the RGB differences. It
requires at least 20,000 changed pixels and the same count as the game.
It keeps `ground-fallback.png` and `ground-restored.png` in the run folder.

### Watch the level loss and repair

[Watch Gull Point for twelve seconds](evidence/ground-recovery.mp4)

The camera approaches the path through fully detailed terrain. At
**4 seconds** the game removes all five height levels. The islands
simplify, the path smooths out and the fence still touches the ground.
The camera moves closer and returns. At **8 seconds** the
game rebuilds the tile and continues past the original viewpoint.

The game draws the terrain, objects, atmosphere and water from each
new eye position. It uses the same camera for the frames on either
side of each edit. Before encoding, frames 95 and 192 must match
`restored.png` byte for byte. Frames 96 and 191 must match
`fallback.png`. The 288-frame sequence has 252 fresh draws.
It holds the camera briefly at each edit so the change is easy to see.
Playback is 24 fps. This offline capture does not measure interactive speed.

All 288 H.264 frames decoded. The source PNG comparisons were exact.
For the compressed movie, FFmpeg measured structural similarity (SSIM)
against the corresponding still converted to BT.709 YUV 4:2:0.

| Frame | State | Decoded SSIM |
| --- | --- | --- |
| 95 | Original | 0.986515 |
| 96 | Levels removed | 0.994585 |
| 191 | Levels still absent | 0.982326 |
| 192 | Levels rebuilt | 0.993966 |

Use the SDK directory from the reproduction below. The storyboard draws
nine selected frames for a quicker check. FFmpeg only encodes the movie.

```sh
(
set -eu
cd "$root/after"
blood test -k 'Gull Point'
../ground-after --storyboard
../ground-after --film
cd prism-results/ground
cmp frame-95.png restored.png
cmp frame-96.png fallback.png
cmp frame-191.png fallback.png
cmp frame-192.png restored.png
ffmpeg -framerate 24 -threads 1 -i frame-%d.png -an -c:v libx264 -threads 1 \
  -vf scale=out_color_matrix=bt709,format=yuv420p -colorspace bt709 \
  -color_primaries bt709 -color_trc bt709 -crf 17 -maxrate 6500k \
  -bufsize 9000k -force_key_frames 4,8 -movflags +faststart ground-recovery.mp4
ffmpeg -v error -xerror -i ground-recovery.mp4 -f null -
)
```

## How the public calls behave

The public fields and signatures stay available. Check the policy before
placing rings. A rejected policy gives a zero scalar or vertex, an empty
index list or `.None` for a ground query. An index list can also be empty
when its exact size would exceed the allocation budget. Never submit a
mesh until the index list has been checked. The following code fits in a
game using the exported kit.

```blood
let p = rakt.spatial.RingPolicy {cells:320,levels:3,cell_m:0.4}
assert rakt.spatial.rings_valid(p)
let indices = rakt.spatial.ring_indices(p)
assert indices.len()==6144000
let tile = rakt.spatial.relief_tile(8,1.0,3) { x, z => 4.0+x+2.0*z }
assert tile.size==8
assert rakt.spatial.relief_at(tile,-5.75,10.5,0.75)==11.25
tile.levels[1].truncate(1)
assert rakt.spatial.relief_at(tile,-5.75,10.5,0.75)==0.0
```

- `rings_valid` checks dimensions, positive finite spacing, the morph
  interval and representable area before any vertex or index arithmetic.
  `ring_cell` and `ring_half` also accept the extra snap level. Morphing
  applies only to drawn levels. Vertex IDs start at zero.
- `ring_center`, `ring_vertex` and `ring_surface` check the eye on the
  shared snap grid. `ring_surface` rejects a point beyond the rings or a
  nonfinite height result. A caller still owns its callback code.
- `relief_tile` returns an empty tile with size zero for a bad request or
  nonfinite generated height. Check the size before publishing a tile.
- `relief_at` checks the base count and the exact lengths of the levels
  it reads. A damaged unused mip cannot affect another level. A missing
  side of a blend, bad coordinate, bad level of detail or nonfinite
  result gives zero displacement. A finite level of detail is clamped.
  Repeating negative coordinates keep the original wrap convention.
  Zero is a valid height too, so keep a separate loading state if the game
  needs to distinguish missing data from flat ground.

## Keeping contact across a moving seam

On small grids the camera could start the next change in terrain detail
before the previous one had finished. A vertex on the coarse rim then
moved away from its matching vertex on the fine rim. The two sides could
also sample different heights. On a 32-cell grid with three levels and
one-metre cells, moving the eye to x = −3.75 m put those vertices at
z = 2 m and z = 1.674 m on the same edge.

The shared rim is halfway to the coarse ring's outer edge. The eye can
be another half snap away. Coarse rings now wait until at least that
distance before changing position, detail or the blend into distant
ground. The inner grid keeps its original transition. The existing
320-cell Alpine grid already has enough space and keeps the same blend.

In the exported consumer, run
`blood test --engine native --release -k 'Gull Point keeps'`.
The test moves the eye 16 m in quarter-metre steps. It measures both
rims at the ridge peak and one micrometre to either side. The first
filtered height at the peak is 2 m. All 390 samples must stay within
10 micrometres of that height.

| Blood 0.0.19 on Linux x86-64 | Samples outside tolerance | Largest distance from 2 m |
| --- | ---: | ---: |
| d1c8750 | 38 | 198.252 mm |
| Delayed transition | 0 | 0.001 mm |

These are CPU contact checks. Device rendering and timing remain open.

## Limits

These checks cover the eleven CPU entry points for terrain rings and
height tiles. Games still need to check the returned index list. A valid
grid can require more than the 128 MiB index cap. Tile construction
accepts power-of-two sides through 4,096 and 1–13 requested levels. A
sample checks only the base length and the levels it reads. A broken
unused level will be detected when a game requests it.

The 2⁵² bound applies in lattice steps, independently on each axis.
At very large distances double precision can still coalesce nearby
world positions. A degenerate triangle cannot provide a reliable
contact, so `ring_surface` skips it and can return `.None`. The engine
checks callback results, but a fault inside game code remains the
game's responsibility. The examples use CPU rendering on Linux. No
MacBook Air or physical graphics device was measured.

## Reproduce

At the repository root, run the focused regressions with Blood 0.0.19.
The second command checks the four existing canvas and view regressions.
The shared suite runs 64 separate CPU buffer rounds with seed 213.

```sh
blood test -k 'ground inputs'
blood test -k 'CPU buffers'
blood test -k 'relief repeats'
blood test -k 'rings tile the ground'
blood test -k 'a moving camera'
blood test -k 'minimum accepted grid'
blood test -k 'bad ring policies'
```

Build a fresh SDK and run the separate game. The toolchain can place a
cache in the temporary directory.

```sh
root="$(mktemp -d)"
mkdir "$root/after"
cp -R examples/consumer/. "$root/after/"
tar -cf - LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal | tar -xf - -C "$root/after/kit"
(cd "$root/after" && blood build groundcheck.main --release -o ../ground-after)
(cd "$root/after" && ../ground-after --untimed)
(cd "$root/after" && blood run ground.main --release)
(cd "$root/after" && blood test -k 'ring ground holds')
```

`--untimed` checks the whole route without a clock. `--stills` writes
only the comparisons to `prism-results/ground/`. The separate Alpine
consumer exercises the existing transition test at 48 places over 4,752
frames.

The [trials](../examples/consumer/groundcheck/trials.blood) start at
seed 213. The first sixteen rounds cover every damage pattern. A
Park–Miller sequence varies the remaining choices, positions, spacing,
IDs and lengths. The control checks a linear height field with a known
interpolation, a plane at every contact, the snapped centre, and the
count, bounds and winding of each band's triangles. The expected result
for the `trials` field is

```json
{"seed":213,"rounds":256,"rejected":2816,"controls":2816,"repaired":256,"index_words":3932160,"digest":53378825}
```

The public regression tests cover two shortened sample lists, an empty
level list, a changed side, and two huge grid requests. On the parent
revision these six cases raised two bounds failures and four integer
overflows. Two further checks exposed accepted bad dimensions and
nonfinite callbacks. Other tests cover signed repeats, huge levels,
failed construction, singleton tiles, the exact 2⁵² boundary, selected
versus unused mips and repaired values.

The grid test also checks every combination of 511 aligned widths and
twelve levels. The morph interval must have positive length. In units
of the finest cell this means `0.55 × cells / 2 < cells / 2 − steps / 2 − 1`.
Multiplying through by forty gives `9 × cells > 40 + 20 × steps`, which
the engine evaluates exactly after checking widths and levels. The
camera test checks 300 pairs of coordinates on three grids, including
both sides of a half step, signed ties and the last exact lattice point.

After the policy, ID and eye checks, a vertex index on either axis is
at most 4,096 and a level is less than twelve. These values fit in a
signed 32-bit integer and convert exactly to a double. Both eye distances
are finite and nonnegative, so a direct comparison picks the larger
one. The last level keeps its entire blend for the finish. It contributes
zero slide to the vertex and the level of detail.

### Finding a vertex without a chain of divisions

A grid with 320 cells across has 321 rows of 321 vertices per level.
For an ID on this grid, dividing by 321 gives the row across all levels.
Dividing the same ID by 103,041 gives the level directly. Subtracting
321 rows per completed level leaves the local row. The remainder of the
first division gives the column. Both divisions can start from the
original ID.

The fourth candidate first checks the policy and the full 64-bit ID
against the exact count. The largest row has 4,097 vertices and its
square is 16,785,409. Even twelve such levels fit in a 32-bit address.
An independent test walks all 309,123 Alpine vertices by row and column.
It calculates both positions, detail level and outer blend from the
camera and cell spacing, and checks every output bit. It also checks
the smallest and largest aligned widths. Bad IDs, widths and level
counts with valid low bits have to fail before conversion.
The native run passed in one walk. The VM exhausted its per-case limit,
so the same 309,123 checks now run in three cases of 103,041 addresses.
All three passed on both backends.

The squared span must be positive and finite. The bits of nonnegative
double values increase in numeric order, so testing the open interval
between zero and positive infinity also admits tiny positive squares.
The test compares the result with the original floating-point
conditions at four fractions for each of the 2,048 exponent patterns.
It covers underflow to zero, the smallest positive square and overflow
to infinity.

## Compare two revisions

The [first measured revision](https://github.com/notakshayp/rakt/commit/e87c290778f427852a2c731b01ef5894e566ad15)
precedes the film export. The intervening film change only added the
moving camera and recording path. The [second engine revision](https://github.com/notakshayp/rakt/commit/8b2591de55f9b6b4d1651186eafdc20e64875dba)
changed vertex addresses and blending. The [third engine revision](https://github.com/notakshayp/rakt/commit/cc7dc0aa9ca3a34c334c18e367a4f78456f2bb0f)
uses the checked coordinate bounds in the blend. The fourth candidate
uses the independent address calculations above. The fifth shares the
checked grid half-width and passes the snapped camera coordinates by
value. The sixth changes only how the engine samples height levels.
All comparisons use
the same pre-film game and the same original SDK for the baseline.
To reproduce them, run from the repository root. Select the engine by
setting `candidate` below. The old SDK receives only valid queries through
`--work` or `--measure`. Do not send it the broken inputs.

```sh
base=6c8b7b262226f14d2026d1954a8729a05bb52efe
client=e87c290778f427852a2c731b01ef5894e566ad15
candidate=$(git rev-parse HEAD)
root="$(mktemp -d)"
for side in before after
do
    engine="$base"
    if test "$side" = after
    then
        engine="$candidate"
    fi
    mkdir "$root/$side"
    git archive "$client":examples/consumer ground groundcheck kit | tar -xf - -C "$root/$side"
    printf '%s\n' 'Workspace {toolchain:"0.0.19",members:["kit","ground","groundcheck"]}' > "$root/$side/workspace.blood"
    git archive "$engine" LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal | tar -xf - -C "$root/$side/kit"
    (cd "$root/$side" && blood build groundcheck.main --release -o "../ground-$side")
done
(cd "$root/after" && blood build groundcheck.compare --release -o ../ground-pairs)
(cd "$root" && ./ground-pairs)
(cd "$root" && ./ground-pairs --measure)
```

For the first measurement use `candidate="$client"`. For the second use
`candidate=8b2591de55f9b6b4d1651186eafdc20e64875dba`. The third used
`candidate=cc7dc0aa9ca3a34c334c18e367a4f78456f2bb0f`. The fourth used
`candidate=f439cf1c84a6753ad53c35729ccc07a6a79836ed` and the fifth used
`candidate=7629f449ad448b174f48016a7284c12a3c61cfdd`. Keep the same Blood
version, machine, core and release mode for both builds.

The first comparison requires matching checksums and zero heap use.
The second records timings on the same machine after a warm-up batch.
The [runner](../examples/consumer/groundcheck/compare.blood) checks the
exact bits of each sum before comparing batch medians. It emits every
pair in the order measured, the third, middle and tenth sorted ratios,
and one verdict per loop. A value below one means the revised loop took
less time.

Run `blood run rakt.bench` from a committed revision for the full shared
report. The **Ground inputs** row uses the latest engine and
`groundcheck.main --benchmark`. It checks results and heap use and records
batch times. The parent comparison is a separate same-host run. Other
engine modules remain under review in #213.

## Paired CPU results

The [twelve pairs](evidence/ground-comparison.json) compare Blood 0.0.19
release builds on an AMD EPYC 9V45 running Linux x86-64. All 786,432
queries per revision per pair retained their exact accumulated sums and
used zero heap allocations.

| Valid loop | Third ratio | Median ratio | Tenth ratio | Under 1% overhead |
| --- | ---: | ---: | ---: | --- |
| `ring_vertex` | 1.0553 | 1.0602 | 1.0770 | No |
| `relief_at` | 0.6177 | 0.6997 | 0.8280 | Yes |
| `ring_surface` | 0.7960 | 0.8168 | 0.8380 | Yes |

**Vertex placement missed the target.** Its median batch took 6.02%
longer and all twelve pairs were slower. Height lookup took 30.03%
less time and contact queries took 18.32% less time at the median.

The [second twelve pairs](evidence/ground-addresses.json) use 32-bit
addresses after the full-width bounds check. The last ring sends its
blend to the outer edge and the others use it for odd-row and odd-column
slides. An independent test compares both edges and the centre on small,
default and maximum-width grids. IDs at the first invalid address, 2³²
and the largest unsigned integer must all fail before conversion.

| Valid loop | Third ratio | Median ratio | Tenth ratio | Under 1% overhead |
| --- | ---: | ---: | ---: | --- |
| `ring_vertex` | 1.0467 | 1.0647 | 1.0729 | No |
| `relief_at` | 0.4706 | 0.5268 | 0.6173 | Yes |
| `ring_surface` | 0.6408 | 0.6845 | 0.7021 | Yes |

The second run still missed the vertex target by measuring 6.47% more
time at the median. One old vertex batch median rose to 526,614 ns in
pair nine. The raw data retains that pair. Eleven of twelve pairs
favoured the original vertex routine. Height lookup and contact queries
used 47.32% and 31.55% less time at the median. All three checksums and
both images repeated exactly. MacBook Air and physical device results
remain open.

The [third twelve pairs](evidence/ground-finite.json) use the checked
finite camera range and exact integer interval test at
[cc7dc0a](https://github.com/notakshayp/rakt/commit/cc7dc0aa9ca3a34c334c18e367a4f78456f2bb0f).
The client, baseline, alternating order and acceptance rule are unchanged.

| Valid loop | Third ratio | Median ratio | Tenth ratio | Under 1% overhead |
| --- | ---: | ---: | ---: | --- |
| `ring_vertex` | 1.0161 | 1.0291 | 1.0355 | No |
| `relief_at` | 0.5454 | 0.6058 | 0.6868 | Yes |
| `ring_surface` | 0.4514 | 0.4773 | 0.4984 | Yes |

Vertex placement still missed the budget. Its median was 2.91% slower
and eleven of twelve pairs took longer. The old batch median in pair
eleven rose to 1,103,193 ns. That pair remains in the results. Height
lookup took 39.42% less time and surface contact took 52.27% less at the
median. The workload checksums and both full images were unchanged.

### Independent addressing and scalar camera coordinates

The [fourth twelve pairs](evidence/ground-independent.json) used the
[independent address calculations](https://github.com/notakshayp/rakt/commit/f439cf1c84a6753ad53c35729ccc07a6a79836ed).
The [fifth twelve pairs](evidence/ground-scalar.json) kept that addressing
and [passed the snapped camera coordinates individually](https://github.com/notakshayp/rakt/commit/7629f449ad448b174f48016a7284c12a3c61cfdd).
The fifth version also reuses the exact integer half-width in the vertex
offsets and the blend interval. The grid is aligned to eight cells.

| Version | Valid loop | Third ratio | Median ratio | Tenth ratio | Under 1% overhead |
| --- | --- | ---: | ---: | ---: | --- |
| Fourth | `ring_vertex` | 0.9503 | 1.0320 | 1.0451 | No |
| Fourth | `relief_at` | 0.6516 | 0.7510 | 0.8941 | Yes |
| Fourth | `ring_surface` | 0.4641 | 0.4753 | 0.5183 | Yes |
| Fifth | `ring_vertex` | 0.9744 | 0.9807 | 1.0023 | Yes |
| Fifth | `relief_at` | 0.5356 | 0.8004 | 1.0217 | No |
| Fifth | `ring_surface` | 0.4510 | 0.4605 | 0.5027 | Yes |

The fourth vertex median was 3.20% slower. Pair 2 recorded a 992,214 ns
vertex batch on the baseline and a 2,033,222 ns contact batch on the
candidate. Pair 12 recorded candidate batches of 615,112 ns for vertices
and 1,864,066 ns for height lookup. The raw tables keep all twelve pairs.

The fifth version met the vertex target. Height lookup was 19.96%
faster at the median but missed the tenth-ratio requirement. The three
highest ratios came from consecutive pairs.

| Pair | Baseline lookup ns | Fifth lookup ns | Ratio |
| ---: | ---: | ---: | ---: |
| 6 | 191,410 | 195,556 | 1.0217 |
| 7 | 172,942 | 195,846 | 1.1324 |
| 8 | 200,124 | 207,735 | 1.0380 |

Pair 9 recorded baseline medians of 979,313 ns for lookup and 2,803,956 ns
for contact. Those delays lowered both ratios. The lookup code was
unchanged between the fourth and fifth versions. The recorded medians
alone cannot identify the source of the variation.

### Independent mip scaling

The sixth version keeps the fifth vertex code. Height lookup still
divides each world coordinate by the tile spacing and checks the result
against 2⁵² before converting any integer address. It checks tile
dimensions and level counts at full width. The clamped level fits in
0–12. A binary64 number with exponent bits `1023 − level` and zero
fraction is exactly 2 raised to the negative level. Multiplying by that
factor rounds the same exact quotient as dividing by the positive power
of two. The two adjacent levels use the original grid coordinates
independently. Each selected slice must have the expected square length
before its checked side is passed as a 32-bit value.

The alternate implementation that halved a previously scaled coordinate
gave 1.0 in a case with an expected height of 0.5. In that test the input
is five negative units of the smallest positive double. Dividing by
eight rounds to one negative unit. Dividing first by four and then by two
rounds to negative zero, which wraps on the other side of the seam. The
test also exercises the other axis and a nonfinite source value.

The regular tests compare all output bits against independent divisions
and floating remainders for 1,491 queries over sides 1–64. They include
both signed lattice limits, non-power-of-two spacing, negative
coordinates, fractional levels and huge finite detail requests. Public
sides with plausible low bits and invalid high bits have to fail.

A separate native release check allocated one tile at a time. It covered
all thirteen power-of-two sides up to 4,096 and all 79 usable combinations
of side and stored level count. It appended each new level with four
distinct corner heights where possible, then compared the exact result
bits at five coordinate pairs for each of four spacings, including
2⁻⁹⁷⁰ and 2⁹⁷⁰. All 1,580 comparisons passed. The normal tests keep the
smaller data set to avoid reserving the largest tile on every run.

The [sixth set of twelve pairs](evidence/ground-scales.json) used
[the independent mip scales](https://github.com/notakshayp/rakt/commit/0260fe6541b62f0311646a399e79a14aaf5ecc69).
All three checksums matched. All three loops met the original limits
on the median and tenth sorted ratios.

| Valid loop | Third ratio | Median ratio | Tenth ratio | Under 1% overhead |
| --- | ---: | ---: | ---: | --- |
| `ring_vertex` | 0.9682 | 0.9784 | 1.0039 | Yes |
| `relief_at` | 0.4588 | 0.5319 | 0.6149 | Yes |
| `ring_surface` | 0.4645 | 0.4796 | 0.4914 | Yes |

This table keeps all 36 new/old ratios in their original pair order.

| Pair | Vertex | Height | Contact |
| ---: | ---: | ---: | ---: |
| 1 | 0.9808 | 0.6149 | 0.4914 |
| 2 | 0.9823 | 0.5040 | 0.4904 |
| 3 | 1.9658 | 0.2224 | 0.1837 |
| 4 | 0.9513 | 0.5391 | 0.4390 |
| 5 | 0.9760 | 0.5892 | 0.4645 |
| 6 | 1.0138 | 0.9605 | 0.4727 |
| 7 | 0.9578 | 0.5055 | 0.4813 |
| 8 | 0.9755 | 0.3151 | 0.4771 |
| 9 | 0.9700 | 0.5585 | 0.4864 |
| 10 | 0.9938 | 0.6554 | 0.4779 |
| 11 | 1.0039 | 0.4588 | 0.4988 |
| 12 | 0.9682 | 0.5247 | 0.4990 |

Vertex placement took 2.16% less time at the median. Two pairs exceeded
1% overhead. Pair 3 took 608,677 ns against 309,626 ns. Pair 6 took
92,820 ns against 91,558 ns. Pair 11 was slower by 0.39%. In pair 3 the
baseline medians also rose to 683,090 ns for height and 2,130,100 ns for
contact. Those two ratios favoured the new code. The corresponding
reductions at the median over all twelve were 46.81% and 52.04%. This
meets the specified aggregate test on this host. Individual calls and
target devices can vary.
