# Curves

[Engine](../engine/curve.blood) · [Example](../examples/consumer/curvecheck/road.blood) · [Check](../bench/curves.blood) · [Issue #278](https://github.com/notakshayp/rakt/issues/278)

`rakt.curve` runs a curve through points, measures it by its real length, and places or bends things along it.

| Before | After moving one point 12 m left and 1 m up |
| --- | --- |
| ![A road with rails and posts swings up a hillside](evidence/curve-before.png) | ![The same road with a wider middle bend](evidence/curve-after.png) |

## Use it

1. Give `build` 2 to 257 points, or up to 256 for a closed curve. Each `Knot` has a position and two handles. The handles are offsets from the point and must face away from each other. A straight stretch needs handles about a third as long as itself.
2. `at(curve, metres)` returns a `Place`: the position, the direction ahead, up and side.
3. `row` spaces marks evenly. Read each one with `mark`, then pass it to `at`.
4. `bend` repeats a small mesh along the curve. In the mesh, X is sideways, Y is up and Z runs from 0 to its length.
5. `change` replaces one point.

Every function that can refuse returns a `Fault` with the reason. None of them traps on bad input. Only `build` can make a `Curve`, and other packages cannot write its fields or decode one from JSON. To save a curve, keep its points, whether it is closed and its up, then build it again. Two curves are the same to the last bit when their `stamp` is equal.

## What is left over

A curve is rarely a whole number of steps long. Steps are never narrower than you ask.

| Rule | Leftover length |
| --- | --- |
| `End` | Stays bare after the last step |
| `Both` | Half stays bare at each end |
| `Share` | Every step widens a little, so nothing is left |

On a closed curve, `marks` counts one mark for each step, so the leftover length adds to the gap before the first mark. `Share` spreads it evenly.

`bend` takes `End` or `Both`, because `Share` would stretch the mesh. A leftover under 0.01 mm is joined to the last piece. To close a loop with no gap, make the piece `length(curve) / count` long.

Distances run along the curve itself. Posts set off to one side stand closer together on the inside of a bend and further apart on the outside.

## The frame

The up direction does not spin around the curve. It uses the double reflection method from Wang, Jüttler, Zheng and Liu, *Computation of Rotation Minimizing Frames*, ACM Transactions on Graphics 27(1), 2008. You choose up at the first point only.

A closed curve usually comes back with its frame turned. That turn is spread evenly along the loop, and `twist` reports it. If it is close to half a turn, a small edit can flip which way it is spread.

This frame is not a level one. A road that climbs while it turns will lean. A 180° hairpin at a 10% grade leans about 18°. The example leans up to 6.9°. For an upright post, use the position and your own up.

## Moving one point

`change` measures again only the segments that touch the point: two, or one at the end of an open curve. The whole curve then equals a new `build` with the same points, bit for bit. If the change is refused, the curve stays as it was.

Some things after the edit do change, and `Edit` reports them:

- Distances shift by `longer`. Pieces and posts after the edit slide along, so bend them again.
- The frame of later segments turns by one angle, `turn`, although their shape is the same. In the example it is 0.2°. It cannot stay both free of twist and unchanged.
- On an open curve, nothing before the distance `from` changes. On a closed curve the frame can turn everywhere.
- Rows belong to the length they were made for. After an edit that changes the length, `marks` and `mark` refuse an old one as `Stale`, so call `row` again.
- `Share` and `Both` depend on the whole length, so their marks move before the edit too.

## Accuracy and refusals

| Limit | Value |
| --- | --- |
| Length of a segment | Estimated error of at most 0.01 mm, or refused. The estimate includes a margin of three, but is not a proof |
| Position at a distance | Within 0.01 mm of SciPy in the checks |
| Up direction | Within 0.01° of SciPy in the checks. No estimate is made for other curves |
| Tightest radius | 1 cm. `radius` reports up to about a tenth less than the true smallest radius |
| Fastest turn | Within 15° of the middle direction over each 1/32 of a segment, which rules out cusps |
| Corner between handles | 0.01° |
| Shortest handle or gap between points | 1 mm |
| Largest coordinate | 1,000 km for points and for the ends of their handles |
| Marks in a row | 65,536 |
| Mesh piece | 4,096 points and 8,192 triangles |
| Bent mesh | 1,048,576 points and as many triangles |

`bend` also refuses a piece whose two ends differ, a triangle that would cover more than half a radian of a bend, and a piece that would fold because it reaches past the centre of a bend. Add cross-sections to follow a tight bend.

## Check it

The **Curves** row in the [shared suite](benchmarks.md) runs this. In an exported SDK:

```sh
blood run curvecheck.main --release
```

| | Before | After |
| --- | ---: | ---: |
| Length | 148.134 m | 166.657 m |
| Largest length, position or piece error | 0.2 µm | 0.3 µm |
| Largest spacing error | 0.9 µm | 1.5 µm |
| Largest frame error | under 0.000001° | under 0.000001° |
| Largest seam gap | 0 at 946 points | 0 at 1,060 points |

The edit recalculated two of four segments and the first nine of the road's 41 pieces came out identical. The demo bends all 41 again. Spacing and piece length are measured by adding up 4,096 chords for each segment, which is itself only good to about a micrometre.

The reference lengths, positions and frames come from SciPy 1.18.1, and mpmath 1.4.1 confirmed the lengths to 30 digits. The script that made them is not in the repository, which holds only Blood code.

On one core of a shared Linux x86-64 virtual machine, a curve of 256 segments takes 2.5 ms to build and 0.03 ms to edit. One lookup takes 0.35 µs. Bending a road of 71,100 points along it takes 5 ms. Bending a strip with 2,048 cross-sections, repeated to 970,752 points, takes 0.16 s.

## Limits

- No snapping, branches, crossings, ground shaping, lanes, cables or editor tools yet.
- No level or banked frame yet.
- `bend` always covers the whole curve. It cannot yet bend only the part after an edit.
- The frame drifts slightly where a segment turns very fast. Over 400 random segments with sharp turns, the method drifted by at most 0.00002°. Drift adds up along a curve.
- Folding is checked for each piece on its own. A bend tight enough to matter is looked at in eight places for each 1/32 of a segment, so a fold much shorter than that can be missed. Two stretches of road that overlap are not detected.
- Not timed on a Mac.
