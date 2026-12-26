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

## Reproduce

At the repository root, run the focused regressions with Blood 0.0.19.
The second command checks the four existing canvas and view regressions.
The shared suite runs 64 separate CPU buffer rounds with seed 213.

```sh
blood test -k 'ground inputs'
blood test -k 'CPU buffers'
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

## Compare two revisions

Use the same shell at the repository root and the temporary path above.
The old SDK only receives precomputed valid queries through `--work`
or `--measure`. Do not send it the broken inputs.

```sh
base=6c8b7b262226f14d2026d1954a8729a05bb52efe
mkdir "$root/before"
cp -R examples/consumer/. "$root/before/"
git archive "$base" LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal | tar -xf - -C "$root/before/kit"
(cd "$root/before" && blood build groundcheck.main --release -o ../ground-before)
(cd "$root/after" && blood build groundcheck.compare --release -o ../ground-pairs)
(cd "$root" && ./ground-pairs)
(cd "$root" && ./ground-pairs --measure)
```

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
