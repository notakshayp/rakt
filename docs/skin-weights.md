# Work out skin weights

[Weights](../engine/weights.blood) · [Example body](../examples/consumer/weightcheck/main.blood) · [Check](../bench/weights.blood)

`rakt.weights` gives a mesh its first skin weights from its triangles and a skeleton made of bone segments. It runs offline on the CPU.

Distance to a bone is measured through the inside of the mesh, so a hand that hangs next to a leg takes little or no weight from it. A plain straight distance drags such parts along.

| Straight distance | Through the mesh | Through a mesh with holes |
| --- | --- | --- |
| ![Webs of skin stretch between the legs](evidence/weights-straight.png) | ![Both legs keep their shape](evidence/weights-inside.png) | ![Both legs keep their shape with an open crown, open feet and a hole in each leg](evidence/weights-holes.png) |

## Which one to use

[`rakt.sight`](skin-weights-sight.md) is a second way that takes the same bones and gives the same layout. It measures along lines of sight instead of through cells. Nothing uses it unless you call it.

| For | Use |
| --- | --- |
| Bodies with limbs closer than two and a half cells, or at any angle | `rakt.sight` |
| Loose trousers without a lining, whose legs touch | `rakt.sight` |
| Close trousers or a shirt without a lining | Either. Cells stay a little closer to the skin |
| Shirts and sleeves with a lining | `rakt.weights`. With sight they follow one bone |
| Trousers with a lining | Neither. Cells tear them, and with sight a leg walks out of them |
| A dress or a cape that hangs well clear of the body | `rakt.weights` |
| Open feet or other holes, with a root on the ground in the bone list | `rakt.weights`, or leave the root out |
| Speed | `rakt.weights`, about six times faster |

## Use it

```blood
let bones:Vec<rakt.weights.Bone> = [.{joint:0,from:hip,to:knee},.{joint:1,from:knee,to:ankle}]
let skin = rakt.weights.bind(part.positions.view_of(),part.indices.view_of(),bones.view_of(),.{cell:0.012},.{})?
part.joints = skin.joints.clone()
part.weights = skin.weights.clone()
```

The result has the layout of `rakt.gltf.Part`, so `rakt.faces.mesh` takes it unchanged. Bones and points must be in the same space.

- **Joints.** `joint` is the number in the skin. Several segments may share one, such as hips with a branch to each leg. A segment without length works as a point.
- **`cell`.** The size of a cell in metres. The narrowest gap that must stay apart needs at least 2.5 cells, whichever way it faces. Limbs that are closer can grow together. A gap of 17 mm needs cells of 6.8 mm or less, and a gap of 5 mm needs 2 mm, which is more than the default limits allow for a whole person.
- **`falloff`.** Weight falls with this power of distance. Higher keeps limbs stiffer and makes joints sharper.
- **`least`.** This much is taken from every share, so small ones go and the rest fade out. What is left under 1/1024 is removed too.

Each point has at most four joints, strongest first. Weights are multiples of 1/65536, so they add up to exactly one as f32, in any order. Equal distances go to the joint that comes first in the bone list. The result depends only on the arguments.

## How it works

1. Cells that a triangle touches are the surface. A cell is inside if at least three of the six directions along the axes leave the mesh more often than they enter it. For this test only, open rims that are close to flat and round are first closed by a virtual cap that runs to the middle of the rim. Long rims, such as an open seam, stay open. Without caps, the gap between two holes that face each other could look closed in. If caps would leave less than half of the inside, as in a body of separate plates, they are not used. A mesh may be inside out as a whole: the winding that fills more cells counts.
2. For each joint, Dijkstra's search runs from the cells its bones pass through to all surface and inside cells. It steps to the 26 cells around each one, but goes past an edge or a corner only where cells with shared sides lead the same way.
3. A point takes its distance from between the middles of the eight cells around it, without reading across a gap. The four nearest joints share the weight.

The idea is geodesic voxel binding: O. Dionne and M. de Lasa, *Geodesic Voxel Binding for Production Character Meshes*, SCA 2013, pages 173–180, [doi:10.1145/2485895.2485919](https://doi.org/10.1145/2485895.2485919). Only its abstract was available while this was written. The inside test, falloff, fading and loose pieces are our own and may differ from the paper. The test for triangles in cells follows Akenine-Möller, *Fast 3D Triangle-Box Overlap Testing*, 2001. Bones are walked as in Amanatides and Woo, *A Fast Voxel Traversal Algorithm*, 1987.

## Bones outside and loose pieces

- A joint whose bones never touch the mesh gets no weight and is listed in `outside`. If that is true of all joints, `bind` refuses with `NoBoneInside`. The usual cause is different units, or triangles that do not agree on which way they wind.
- A separate piece that no bone reaches, such as a button, follows the one bone nearest to it in a straight line. The whole piece gets that bone, so it never bends. `report` counts these pieces and their points.
- A point that no triangle uses follows its own nearest bone, wherever it lies.

## Limits and refusals

`plan` checks the input and returns the grid size, bytes and work before anything runs. `Limits` caps points, triangles, bone segments, cells and work. Work counts every loop, including long bones, loose pieces and caps. `bind` refuses with a `Refusal` instead of trapping: empty input, an index count that is not a multiple of three, indices out of range, coordinates that are not finite or beyond 10⁹ m, a mesh with no size, joint numbers over 65,534, bad settings, and anything over a limit.

`volume`, `distances` and `reach` give the steps on their own, for checks and tools. Other packages can read a `Volume` but cannot build or change one, so a broken one never reaches the search.

## Targets

These were chosen before the first measurement.

| Target | Limit | Measured | |
| --- | --- | --- | --- |
| Time for 100,000 points and seven joints, one thread, release build | 5 s | 0.23 s for 109,312 points | Met |
| Longest stretch of any edge over the 20 test poses, posed length over rest length | 3.0 | 2.67 | Met on the bodies below, not at every tilt |
| Weight of one leg's joints on any point of the other leg below the crotch | 0.01 | 0.18 | **Missed** |

The gap target is missed near the crotch. The legs are 30 mm apart up to a height of 0.78 m and join at 0.82 m, and the skin just below the join is shared so that it can stretch. Below 0.70 m at most 0.022 crosses on the bodies below, against 0.28 with straight distance.

The result depends a little on how the mesh lies in the grid. In 48 random turns of the closed body, 47 stayed under a stretch of 3.0 and one did not: by 70.8 degrees about (0.067, −0.668, −0.741) it reaches 3.04, and 3.11 with 109,312 points. There 0.22 crosses the whole gap. Over all 48 turns at most 0.030 crosses below 0.70 m. In 40 other random turns the closed body went over the limit twice, with 3.04 at most, and the body with holes once, by a hair (3.0001). At most 0.031 crossed below 0.70 m.

An earlier version reported this target as met because it measured only below 0.70 m. The limits have not changed. The defaults have: `falloff` went from 4 to 2 and `least` from 0.01 to 0.1. They were chosen on this one figure.

## Check it

The **Skin weights** row in the [shared suite](benchmarks.md) makes a figure whose legs are 30 mm apart, weighs it with 12 mm cells and bends it with `rakt.faces`. The control uses straight distance with the same settings. In an exported SDK:

```sh
blood run weightcheck.main --release
```

| Body | Points | Longest stretch | Straight distance | Across the whole gap | Straight distance | Below 0.70 m | Straight distance |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Closed | 13,274 | 2.67 | 6.44 | 0.148 | 0.280 | 0.005 | 0.280 |
| With holes, 284 open edges | 12,753 | 2.67 | 6.44 | 0.145 | 0.280 | 0.004 | 0.280 |
| Fine | 109,312 | 2.66 | 6.28 | 0.183 | 0.283 | 0.010 | 0.283 |
| Closed, turned by 45 degrees | 13,274 | 2.43 | 6.44 | 0.169 | 0.280 | 0.022 | 0.280 |
| With holes, turned by 45 degrees | 12,753 | 2.43 | 6.44 | 0.166 | 0.280 | 0.021 | 0.280 |

Time is the median of five runs on a shared Linux x86-64 virtual machine. The run may hold up to 44 MB besides its input. Outside the suite, stretch was 2.64 for the same body with 595,174 points, and at most 2.88 when turned by 15, 30, 60 and 75 degrees about the vertical.

`--grid` also saves the filled cells and 84 distances as `prism-results/weights/grid.json`. A separate search with SciPy 1.18.1 on those cells, written from the rules above, gave the same distances to within 4 × 10⁻¹⁶ m.

## Pick settings

A softer falloff spreads the bend and lets more weight cross near a join. All rows are the bodies above.

| `falloff` | `least` | Longest stretch | Across the whole gap | Below 0.70 m |
| ---: | ---: | ---: | ---: | ---: |
| 2 | 0.1, the default | 2.67 | 0.183 | 0.022 |
| 2 | 0.15 | 3.22 | 0.135 | 0 |
| 3 | 0.05 | 3.19 | 0.140 | 0.009 |
| 3 | 0.1 | 3.70 | 0.097 | 0 |
| 4 | 0.02 | 3.79 | 0.103 | 0.006 |

No setting tried brought the whole gap under 0.01.

## Limits of the method

- **Clothes over limbs.** The space under a dress or a wide coat looks the same as a limb with open ends, so it is filled and the legs share weight through it. Weigh the body alone, then the clothes.
- **Winding.** Triangles must agree on which way they wind. If they do not, or if every triangle is doubled for both sides, the inside stays closed. Bones in the middle of a limb then touch nothing, and `bind` lists their joints in `outside` or refuses.
- **Separate plates.** If one limb is made of plates that do not share points and the rest is not, the caps can leave that limb hollow. Join points in the same place first.
- **Long openings.** A strip about a cell wide that is missing along both legs can leave part of a limb hollow, and its joint without weight. A single-sided sheet that wraps 220 degrees around the body and faces it, such as a cape, hollowed out part of a leg.
- **Many joints at one place.** Four weights cannot stand for five joints that are equally near. The weights change fast around such a place, for example in the middle of a hub with many arms.
- **Distance.** Steps through cells make distances up to 13% longer than the shortest way in open space.
- Four weights only. Painting, mirroring, copying and showing weights are not part of this.
- Not tried on a scanned or hand-made character, or timed on a Mac.
