# Many lamps and shadows

[Lamps and sun](../engine/lamps.blood) · [Lamp shadows](../engine/lamps_atlas.blood) · [Example](../examples/consumer/prism/market.blood) · [Check](../bench/market.blood)

`rakt.lamps` prepares light for a whole frame: which lamps matter where, the sun's shadow pictures, and shadows of local lamps in one picture of fixed size. This is the CPU reference that the Metal renderer will follow.

![A night market with 1, 32 and 256 lamps, and how many lamps each pixel looks at](evidence/lamps.png)

The last picture counts lamps for each pixel, from blue for few to red for 24 or more.

## Many lamps

A `Lamp` has a place, a reach and a power, and can be a spot. Its light falls with the square of the distance and ends exactly at its reach.

`sort` cuts the view into 16 × 9 × 24 boxes that grow with distance and lists the lamps that can reach each one. `near` gives the part of the list for a pixel. A box holds up to 64 lamps, and `spilled` counts any that did not fit.

## The sun

For fixed memory and a maximum number of redraws each frame, use [paged sunlight](sun-pages.md).

1. `rings` plans up to eight pictures, small ones near the eye and large ones far away. Take the direction from `rakt.atmosphere.sunlight`.
2. `cast` draws them.
3. `sunlit` tells how much sun reaches a place. Neighbouring rings mix over the last tenth, so no line shows.

Each ring keeps its size when the view turns and moves in whole texels. Shadows of still things therefore do not flicker.

## Shadows of lamps

`refresh` gives lamps their place in a 2,048 × 2,048 picture with 148 tiles of three sizes. The most important lamps get large tiles. A tile stays until its lamp or something near it moves. At most `budget` tiles are drawn in a frame.

A lamp that waits for its first tile stays dark, so light never shines through walls. `Work` reports what was kept, drawn, waiting and refused.

## Point shadow faces

Give `refresh` the current triangles and a `Moved` sphere enclosing **both** the previous and current positions of every changed caster. Include the old position for removal and the new one for insertion. A stationary point lamp keeps the faces that no sphere can touch. The test allows for the near plane and the 4% overlap between faces. A caster crossing a seam may need two faces or more. Moving the lamp can invalidate all six.

The [wheel example](../examples/consumer/prism/shadow_faces.blood) moves a caster under a fixed lamp. Both frames below have the same camera, wheel position and one-tile redraw budget. Previously the update could spend that tile on a different face. The wheel moved right while its shadow stayed left.

| Previous atlas, `ab75144` | Face selection |
| --- | --- |
| ![Wheel on the right with its shadow still on the left](evidence/wheel-before.png) | ![Shadow beneath the moved wheel on the right](evidence/wheel-after.png) |
| 1 drawn, 0 kept, 5 waiting | 1 drawn, 5 kept, 0 waiting |
| 15,123 pixels differ from a fresh draw | All 230,400 pixels and all 4,194,304 depth values match |

Reproduce the **Point shadow faces** row from the repository root with Blood 0.0.19. The export uses the committed revision.

```sh
set -e
stage=$(mktemp -d)
git archive HEAD examples/consumer | tar -xf - -C "$stage"
consumer="$stage/examples/consumer"
git archive HEAD LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal | tar -xf - -C "$consumer/kit"
(cd "$consumer" && blood run prism.shadow_faces --release)
cmp "$consumer/prism-results/shadows/one.png" "$consumer/prism-results/shadows/full.png"
```

For the control run, change only the atlas in that temporary SDK. The check exits with code 1 and still writes both captures. Restore the current atlas afterwards.

```sh
git show ab75144:engine/lamps_atlas.blood > "$consumer/kit/engine/lamps_atlas.blood"
status=0
(cd "$consumer" && blood run prism.shadow_faces --release) || status=$?
git show HEAD:engine/lamps_atlas.blood > "$consumer/kit/engine/lamps_atlas.blood"
test "$status" -eq 1
```

These are CPU reference results on Linux x86-64. The test measures work and exact agreement in one scene. It gives no GPU timings. When only a caster moves, an existing shadow may stay stale until its turn. The sun rings and fixed atlas size are unchanged.

### Moving a lamp while the atlas is busy

A depth map drawn from another lamp position cannot be read from the new position. The wheel check also moves the lamp 1.6 m to the right while keeping the wheel and camera fixed. It stops drawing for one frame and checks the shadow at the point on the floor directly behind the wheel hub. Repeat the control above with `029745f` as the atlas revision to isolate this case.

| CPU reference | 029745f | Current |
| --- | --- | --- |
| Old tile indices exposed at zero budget | 6 | 0 |
| Fraction of light at the blocked point | 1.0 | 0.0 |
| New shadow correct after drawing six tiles | Yes | Yes |

Until each new projection is drawn, `lit` returns zero and `lamp_tiles` reports −1 for that face. This prevents light shining through a blocker. The trade-off is a dark face while waiting, which can persist if the lamp moves every frame and the budget stays too low. A moved tile retains its place in the redraw queue, behind never-drawn tiles. No device timing or coarse shadow fallback is included.

## Check it

The **Many lamps and shadows** row in the [shared suite](benchmarks.md) walks through the market for 180 frames. In an exported SDK:

```sh
blood run marketcheck.main --release
```

| Measured | 1 lamp | 32 lamps | 256 lamps |
| --- | ---: | ---: | ---: |
| Largest difference from asking every lamp | 0 | 0 | 0 |
| Lamps a point looks at, mean | 0.8 | 4.0 | 17.3 |
| Most lamps in one box | 1 | 12 | 57 |
| Sorting lamps, p95 | 0.08 ms | 0.25 ms | 1.4 ms |
| Places where a lamp's shadow differs from a ray | 0.9% | 1.2% | 1.5% |
| Shadow tiles wanted, most | 6 | 152 | 228 |
| Tiles drawn in a frame, most | 6 | 8 | 8 |
| Waiting once the walk stops | 0 | 0 | 0 |

| Sun, four rings of 1,024 | Result |
| --- | ---: |
| Places that differ from a ray, of 3,389 | 1.6% |
| Least light on open ground | 100% |
| Most light deep under a roof | 0 |
| Mean step between two rings | 0.012 |
| Change of still shadows while the view creeps | 0 |
| The same without whole-texel steps | 0.0022 a frame |
| Drawing all rings on the CPU | 53 ms |

Shadow differences are at soft edges and very thin posts. The lamp shadows and the sun use 16.8 MB each. Times are from one core of a shared Linux x86-64 virtual machine.

## Limits

- The Metal renderer does not use this yet. GPU time and memory are not measured. [`rakt.kernels.shine`](shared-shaders.md) lights a picture on a graphics device, tried on a software one. Drawing the shadow pictures there is still open.
- With 256 lamps, 48 cast shadows, and up to 82 of their tiles did not fit at once. The least important sides then stay dark.
- Thin things far away can lose their shadow between texels.
- Lamps are points. They have no size of their own.
