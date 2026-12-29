# Work out skin weights

[Weights](../engine/weights.blood) · [Example body](../examples/consumer/weightcheck/main.blood) · [Check](../bench/weights.blood)

`rakt.weights` gives a mesh its first skin weights from its triangles and a skeleton made of bone segments. It runs offline on the CPU.

Distance to a bone is measured through the inside of the mesh, so a hand that hangs next to a leg takes little or no weight from it. A plain straight distance drags such parts along.

| Straight distance | Through the mesh | Through a mesh with holes |
| --- | --- | --- |
| ![Webs of skin stretch between the legs](evidence/weights-straight.png) | ![Both legs keep their shape](evidence/weights-inside.png) | ![Both legs keep their shape with an open crown, open feet and a hole in each leg](evidence/weights-holes.png) |

## Use it

```blood
let bones:Vec<rakt.weights.Bone> = [.{joint:0,from:hip,to:knee},.{joint:1,from:knee,to:ankle}]
let skin = rakt.weights.bind(part.positions.view_of(),part.indices.view_of(),bones.view_of(),.{cell:0.012},.{})?
part.joints = skin.joints.clone()
part.weights = skin.weights.clone()
```

The result has the layout of `rakt.gltf.Part`, so `rakt.faces.mesh` takes it unchanged. Bones and points must be in the same space.

- **Joints.** `joint` is the number in the skin. Several segments may share one, such as hips with a branch to each leg. A segment without length works as a point.
- **`cell`.** The size of a cell in metres. Make it at most half of the narrowest gap that must stay apart. Limbs closer than two cells can grow together.
- **`falloff`.** Weight falls with this power of distance. Higher keeps limbs stiffer and joints sharper.
- **`least`.** This much is taken from every share, so small ones go and the rest fade out without a jump. What is left under 1/1024 is removed too.

Each point has at most four joints, strongest first. Weights are multiples of 1/65536, so they add up to exactly one as f32, in any order. Equal distances go to the joint that comes first in the bone list. The result depends only on the arguments.

## How it works

1. Cells that a triangle touches are the surface. A cell is inside if at least three of the six directions along the axes leave the mesh more often than they enter it. Holes and open ends therefore do little harm.
2. For each joint, Dijkstra's search runs from the cells its bones pass through to all surface and inside cells, with 26 neighbours for each cell.
3. A point takes the least distance over its cell and the 26 around it. The four nearest joints share the weight.

The idea is geodesic voxel binding: O. Dionne and M. de Lasa, *Geodesic Voxel Binding for Production Character Meshes*, SCA 2013, pages 173–180, [doi:10.1145/2485895.2485919](https://doi.org/10.1145/2485895.2485919). Only its abstract was available while this was written. The inside test, falloff, fading and loose pieces are our own and may differ from the paper. The test for triangles in cells follows Akenine-Möller, *Fast 3D Triangle-Box Overlap Testing*, 2001.

## Bones outside and loose pieces

- A joint whose bones never touch the mesh gets no weight and is listed in `outside`. If that is true of all joints, `bind` refuses with `NoBoneInside`. The usual cause is different units.
- A separate piece that no bone reaches, such as a button, follows the one bone nearest to it in a straight line. The whole piece gets that bone, so it never bends. `report` counts these pieces and their points.
- A point that no triangle uses is handled the same way, on its own.

## Limits and refusals

`plan` checks the input and returns the grid size, bytes and work before anything runs. `Limits` caps points, triangles, bone segments, cells and work. `bind` refuses with a `Refusal` instead of trapping: empty input, an index count that is not a multiple of three, indices out of range, coordinates that are not finite or beyond 10⁹ m, a mesh with no size, joint numbers over 65,534, bad settings, and anything over a limit.

`volume`, `distances` and `reach` give the steps on their own, for checks and tools. Other packages can read a `Volume` but cannot build or change one, so a broken one never reaches the search.

## Targets

These were chosen before the first measurement.

| Target | Limit | Measured | |
| --- | --- | --- | --- |
| Time for 100,000 points and seven joints, one thread, release build | 5 s | 0.19 s for 109,312 points | Met |
| Weight of one leg's joints on any point of the other leg below the crotch (height 0.7 m) | 0.01 | 0.0024 | Met |
| Longest stretch of any edge over the 20 test poses, posed length over rest length | 3.0 | 3.4 to 4.7 | **Missed** |

After the first measurement, two hard cuts were replaced by fading and `least` went from 0.01 to 0.02. The targets did not change.

## Check it

The **Skin weights** row in the [shared suite](benchmarks.md) makes a figure whose legs are 30 mm apart, weighs it with 12 mm cells and bends it with `rakt.faces`. The control uses straight distance with the same falloff. In an exported SDK:

```sh
blood run weightcheck.main --release
```

| Body | Points | Across the gap | Straight distance | Longest stretch | Straight distance |
| --- | ---: | ---: | ---: | ---: | ---: |
| Closed | 13,274 | 0 | 0.189 | 3.44 | 5.06 |
| With holes, 284 open edges | 13,274 | 0.0011 | 0.189 | 3.42 | 5.06 |
| Fine | 109,312 | 0.0024 | 0.193 | 4.69 | 5.41 |

Time is the median of five runs on a shared Linux x86-64 virtual machine. The run may hold up to 21 MB besides its input. `--grid` also saves the filled cells and 84 distances as `prism-results/weights/grid.json`. A separate search with SciPy 1.18.1 on those cells, started by the same rule, gave the same 84 distances with no difference.

## Limits of the method

- The worst stretch is in the crotch when the legs spread by 80 degrees. The two legs trade weight there within a few centimetres. With `falloff` 2 and `least` 0.01 the stretch stays under 2.8, but 0.096 of the weight then crosses to the other leg. No setting tried met both targets.
- Triangles must agree on which way they wind. If they do not, less of the inside is filled and distance runs along the surface.
- Steps through cells make distances up to 13% longer than the shortest way.
- Four weights only. Painting, mirroring, copying and showing weights are not part of this.
- Not tried on a scanned or hand-made character, or timed on a Mac.
