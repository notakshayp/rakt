# Work out skin weights

[Weights](../engine/weights.blood) · [Example body](../examples/consumer/weightcheck/main.blood) · [Check](../bench/weights.blood)

`rakt.weights` gives a mesh its first skin weights from its triangles and a skeleton made of bone segments. It runs offline on the CPU.

A point takes weight from the bones that it sees through the inside of the mesh. Where it sees none, distance runs on along the surface. So a hand that hangs next to a leg takes no weight from it, however narrow the gap is. A plain straight distance drags such parts along.

| Straight distance | Line of sight | Line of sight, mesh with holes |
| --- | --- | --- |
| ![Webs of skin stretch between the legs](evidence/weights-straight.png) | ![Both legs keep their shape](evidence/weights-inside.png) | ![Both legs keep their shape with an open crown, open feet and a hole in each leg](evidence/weights-holes.png) |

## Use it

```blood
let bones:Vec<rakt.weights.Bone> = [.{joint:0,from:hip,to:knee},.{joint:1,from:knee,to:ankle}]
let skin = rakt.weights.bind(part.positions.view_of(),part.indices.view_of(),bones.view_of(),.{},.{})?
part.joints = skin.joints.clone()
part.weights = skin.weights.clone()
```

The result has the layout of `rakt.gltf.Part`, so `rakt.faces.mesh` takes it unchanged. Bones and points must be in the same space.

- **Joints.** `joint` is the number in the skin. Several segments may share one, such as hips with a branch to each leg. A segment without length works as a point. **Leave out every bone that should not move skin**, wherever it lies, also a root on the ground. Give the last joint of a chain a segment to its tip: as a point, a head joint loses most of the head to the neck.
- **`reach`.** The only setting. A joint has no weight on a point from this many times the distance of the nearest joint. More spreads a bend, less keeps limbs apart.

Each point has at most four joints, strongest first. Weights are multiples of 1/65536, so they add up to exactly one as f32, in any order. Shares under 1/1024 are removed. Equal distances go to the joint that comes first in the bone list. The result depends only on the arguments. There is no grid to line up with, so turning the mesh changes nothing but rounding.

## How it works

1. Points in the same place count as one, so seams between materials do not matter. The same place means closer than a millionth of the skeleton's longest side, measured point to point. The size of the mesh does not count, so a floor or a sky changes nothing. A row of such points is one place too.
2. For each point and joint, take the nearest place on the joint's segments. The point sees it if the line to it starts under the surface and no other triangle of the same connected piece is in the way. The distance is then straight. A line that only touches an edge counts as blocked. Each larger piece has a search grid of its own, which only saves time.
3. Distances spread from there along the edges of the mesh with Dijkstra's search. That gives the shortest way for joints that a point does not see.
4. The five nearest joints share the weight by the square of a line that falls from one at the nearest distance to zero at `reach` times that. The share of the fifth is taken from all, so that joints can trade places without a jump.

Holes need no repair, because no step has to know what is inside. The mesh may be inside out as a whole.

Measuring distance through the inside is the idea of O. Dionne and M. de Lasa, *Geodesic Voxel Binding for Production Character Meshes*, SCA 2013, pages 173–180, [doi:10.1145/2485895.2485919](https://doi.org/10.1145/2485895.2485919). This is a different method without voxels. Lines are tested against triangles as in Möller and Trumbore, *Fast, Minimum Storage Ray/Triangle Intersection*, 1997, and walk a grid as in Amanatides and Woo, *A Fast Voxel Traversal Algorithm*, 1987. That grid only makes the search faster and does not change the result.

## Bones outside and loose pieces

- A joint gets no weight and is listed in `outside` if no point sees it, or only behind five nearer ones. If that is true of all joints, `bind` refuses with `NoBoneInside`. The usual cause is different units.
- A separate piece that sees no bone, such as a button or a floor, follows the one bone nearest to it in a straight line. The whole piece gets that bone, so it never bends. `report` counts these pieces and their points.
- A point that no triangle uses follows its own nearest bone, wherever it lies.

## Limits and refusals

`plan` checks the input and returns the most bytes a run holds and the work known beforehand. `Limits` caps points, triangles, bone segments and work. How many triangles stand in the way of a line is not known in advance, so `bind` counts as it goes and refuses with `Work` once it passes the limit. `report.work` has the total. `bind` refuses with a `Refusal` instead of trapping: empty input, an index count that is not a multiple of three, indices out of range, coordinates that are not finite or beyond 10⁹ m, a mesh smaller than 10⁻¹⁰⁰ m, joint numbers over 65,534, a `reach` outside 1.01 to 16, and anything over a limit.

## Targets

These were chosen before the first measurement of the first version and have not changed.

| Target | Limit | Measured | |
| --- | --- | --- | --- |
| Time for 100,000 points and seven joints, one thread, release build | 5 s | 1.3 to 1.9 s for 109,312 points | Met |
| Longest stretch of any edge over the 20 test poses, posed length over rest length | 3.0 | 2.79 at most | Met |
| Weight of one leg's joints on any point of the other leg below the crotch | 0.01 | 0.045 below, 0.072 at most | **Missed** |

The legs are 30 mm apart up to a height of 0.78 m and join at 0.82 m. The skin just below the join is shared so that it can stretch. Below 0.70 m nothing crosses.

The highest figures come from 60 bodies with 7,000 to 30,000 points, turned at random, half of them with holes. The version before this one filled the mesh with cells. On the same 60 bodies it stretched up to 3.14, over the limit on three, and let 0.232 across the gap.

## Check it

The **Skin weights** row in the [shared suite](benchmarks.md) makes the figure, weighs it and bends it with `rakt.faces`. The control uses straight distance with the same settings. In an exported SDK:

```sh
blood run weightcheck.main --release
```

| Body | Points | Longest stretch | Straight distance | Across the whole gap | Straight distance |
| --- | ---: | ---: | ---: | ---: | ---: |
| Closed | 13,274 | 2.73 | 10.55 | 0.010 | 0.266 |
| With holes, 284 open edges | 12,753 | 2.73 | 10.55 | 0.010 | 0.266 |
| Fine | 109,312 | 2.73 | 10.74 | 0.045 | 0.271 |
| Closed, turned by 45 degrees | 13,274 | 2.63 | 10.55 | 0.010 | 0.266 |
| With holes, turned by 45 degrees | 12,753 | 2.63 | 10.55 | 0.010 | 0.266 |

The body is exactly symmetric, so some lines run along an edge and rounding decides them. That is why the turned rows differ a little. Without that symmetry all angles gave the same figures.

Time is the median of five runs, on a shared Linux x86-64 virtual machine where that median varied as shown. The run may hold up to 42 MB besides its input. With 900 joints in place of the nine bones it took 1.7 to 2.7 s.

A separate program with SciPy 1.18.1 worked the weights out again from the rules above. It tests every line against every triangle, decides what is inside by winding number and runs a full search for each joint. On a closed body, the same body turned, and one with arms, all weights agree to within 2.1 × 10⁻⁵. Rounding to 1/65536 explains that.

### Other shapes

Measured outside the suite with the default setting.

| Body | Longest stretch | Across the whole gap | Below 0.70 m |
| --- | ---: | ---: | ---: |
| Legs 10 mm apart, also with holes that face each other | 2.54 | 0.250 | 0 |
| Legs 5 mm apart | 2.74 | 0.329 | 0 |
| Cut into four parts with points of their own | 2.60 | 0.050 | 0 |
| With a floor, which stays rigid | 2.60 | 0.050 | 0 |
| With a cape, a dress or other clothes | 2.60 | 0.050 | 0 |

Legs that are closer together also share more skin at the join, so more crosses just below it.

### Clothes

**Use clothes without a lining, as one open layer.** A garment with a thickness has its bones on the outside. Its lining hides them from the outer layer, so most of the garment follows one bone and the legs or arms walk out of it.

These garments were cut from the body and moved out, on the same poses. The first version is the one that filled the mesh with cells. Drift is how far a garment point moves from the skin that it was cut from.

| Garment | Longest stretch | Largest drift | First version | First version |
| --- | ---: | ---: | ---: | ---: |
| Trousers without a lining | 2.4 | 44 mm | 8.1 | 143 mm |
| Shirt without a lining | 1.8 | 18 mm | 2.0 | 17 mm |
| Trousers, 3 mm thick | 2.3 | **808 mm** | 15.7 | 197 mm |
| Shirt, 5 mm thick | 1.0 | **500 mm** | 2.0 | 25 mm |
| Sleeves, 3 mm thick | 1.0 | **199 mm** | 1.6 | 13 mm |
| Shoes, 5 mm thick | 1.0 | 9 mm | 15.2 | 130 mm |
| Open dress, well clear of the legs | 5.8 | | 3.6 | |
| Open cape | 3.6 | | 1.0 | |

So open clothes that follow the limbs do better with lines of sight. Shirts and sleeves with a lining did better with cells, and so did a dress or a cape that hangs well clear of the body. Trousers with a lining tear with cells too: paint those by hand.

### A real character

[Animated Human](https://opengameart.org/content/animated-human-low-poly) by Quaternius (CC0 1.0) has 791 points and weights made by hand for 34 joints. It is not part of this repository. The strongest joint is the same as by hand on 92% of points. Over 11 simple poses the longest stretch was 2.47, and 2.09 by hand. On this character the first version did about as well: 91% and 2.44. By hand, up to 0.48 of one leg is on the other near the crotch, and 0.44 here.

## Pick a setting

All rows are the 60 random bodies.

| `reach` | Longest stretch | Across the whole gap | Below 0.70 m |
| ---: | ---: | ---: | ---: |
| 2.0 | 3.10, over 3.0 on two | 0.041 | 0 |
| 2.1, the default | 2.79 | 0.072 | 0 |
| 2.25 | 2.51 | 0.114 | 0 |

No setting tried met the gap and stretch targets together.

## Limits of the method

- **Arms that hang close to the body.** Skin in the armpit is near both. With an arm raised by 90 degrees from hanging, an edge there grew 6.7 times as long, against 12.9 with the first version. Where a hand touches the hip as one surface, they stick together. A pose with the arms out works best.
- **Clothes over limbs.** A dress or a cape sees the bones and bends with them, but tears where the legs part: up to 5.8 and 3.6 times. None of them change the weights of the body.
- **Bones outside, seen through an opening.** Skin sees any bone through a hole. On a body with open feet, a root point on the ground stretched the skin 14 times. The first version ignored it. Leave such bones out. Points on the rim at a sharp edge can also see a limb right next to it.
- **Clothes with a lining** mostly follow one bone. `loose_pieces` counts the ones that see no bone at all, but trousers can see one along the hem and are not counted.
- **Folds and slivers.** At a corner folded back on itself the side that a line starts on can be wrong.
- **Winding.** Triangles must agree on which way they wind. Parts that do not may take weight from bones outside them, or none.
- **Many joints at one place.** Four weights cannot stand for five joints that are equally near. The weights change fast around such a place.
- **Large triangles.** Distance along the surface follows edges, so it is longer than the true way on a coarse mesh.
- **Slow shapes.** Many thousands of triangles around one point, or long thin ones on top of each other, make every line slow. The work limit stops such a run.
- Four weights only. Painting, mirroring, copying and showing weights are not part of this.
- Not tried on a scanned character or timed on a Mac.
