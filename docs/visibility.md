# Visibility for a camera, two reflections and a light

The [Prism demo](../examples/consumer/prism/visibility.blood) tests five objects against four views. Post 2 sits above the camera's top edge. Reusing the camera list would lose it in both reflections. The light also needs caster 4 on the right.

| World-space bounds | Camera | Water at 0 m | Water at 1 m | Light |
| --- | --- | --- | --- | --- |
| 1 · Low buoy | Yes | Yes | No | Yes |
| 2 · High post | No | Yes | Yes | Yes |
| 3 · Submerged object | Yes | No | No | Yes |
| 4 · Offscreen caster | No | No | No | Yes |
| 5 · Near-plane crossing | Yes | No | No | Yes |

Run `blood run rakt.bench` from a clean checkout with Blood 0.0.19. Look for **Prism visibility** in the [portable report](benchmarks.md). For just the fixture, export the consumer package from the repository root.

```sh
set -e
stage=$(mktemp -d)
git archive HEAD examples/consumer | tar -xf - -C "$stage"
root="$stage/examples/consumer"
git archive HEAD LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood | tar -xf - -C "$root/kit"
cd "$root"
blood test
blood run prism.visibility
```

Expected output

```json
{"ok":true,"camera":[1,3,5],"reflection_y0":[1,2],"reflection_y1":[2],"light":[1,2,3,4,5],"reverse_winding":true}
```

## Build the lists

1. Supply a `rakt.spatial.Aabb` per instance with a stable ID and finite, ordered corners in world metres. Invalid bounds are skipped.
2. Construct each [frustum](../engine/visibility.blood) once with `rakt.spatial.projection_frustum(p)`. It takes the existing `Projection` including aspect, near plane, optional far limit and lens shifts. Invalid projections select nothing.
3. For each horizontal water surface use `rakt.spatial.reflection_frustum(p,water_y)`. Use the resulting lens basis for projection. The flag `reverse_winding` indicates a left-handed basis. Reverse the front-face convention once if face culling is enabled. The last plane keeps the original viewer's side of the water.
4. Optional world-space cuts use `view.planes.push(.{origin:point,normal:inward})`. Planes keep points at nonnegative signed distance. Build a light camera separately for perspective shadows.
5. Pass every view the complete set of bounds. `rakt.spatial.visible_ids(view,boxes.view_of())` returns a new list in input order. For a single instance use `rakt.spatial.intersects(view,box)`.

For each plane the test checks the corner furthest along the inward normal. A box is rejected if even this corner is outside. Contact and straddling boxes survive. Some objects near frustum corners may survive all planes without actually entering the frustum.

This CPU fixture measures candidate IDs. Occlusion, GPU-resident chunks, triangle clipping, rendered ID parity against an unculled reference and the 30-second timing path remain open in [#12](https://github.com/notakshayp/rakt/issues/12).

## Occlusion after the opaque pass

A camera can see the bounds of a tree even when a ridge hides every pixel. Use [occlusion](../engine/occlusion.blood) to skip such trees in a second draw. The game chooses the opaque occluders. Build a fresh depth image for each camera, reflection or perspective light on every frame, including cuts. Supply bounds that enclose all animated vertices for that draw.

```blood
let report = rakt.spatial.occlusion(rakt.spatial.view_projection(f),f.depth.view_of(),boxes.view_of(),false)
for decision in report.decisions {
    if decision.reason is .Occluded { continue }
    // Submit the geometry for decision.id.
}
```

The input is one reciprocal camera-axis distance in metres⁻¹ per pixel, bottom row first. Zero means clear. Leave holes clear after alpha testing. Transparent layers cannot supply opaque depth. A Metal depth attachment with near/z values would need conversion and matching row orientation. Use this path only with matching projection, viewport, coverage and sample positions. Discard depth from previous frames.

The engine reduces 2×2 blocks to the minimum reciprocal depth, retaining odd edges. It projects all eight corners, pads the screen rectangle by a pixel and tests at most four covering blocks. The closest corner must be strictly behind all of them with a depth margin. A clear sample can keep additional geometry. Decisions preserve input order.

| Reason | What to do |
| --- | --- |
| Reference | The final argument was true. Submit all candidates without building the hierarchy. |
| Uncertain | Submit. Check lens, depth dimensions, bounds and upstream frustum filtering. |
| Near | Submit. At least one corner is at or behind the near plane. |
| Exposed | Submit. The hierarchy cannot prove complete coverage. |
| Occluded | Skip this object for this view and frame only. |

Run `blood run prism.ridge` in the isolated package above. The [route](../examples/consumer/prism/ridge.blood) submits 656 trees at 320 × 180. Twelve poses approach a split ridge and twelve more cross into the open, including a sudden turn and a cut back. The test compares every CPU depth, ID and color against drawing every tree. A visible tree through the gap at the first pose is required. Each half reports candidate, rejected and submitted counts, total CPU selection time (including the hierarchy), selected draw time and reference draw time in nanoseconds. Both draws exclude the shared ridge pass.

Run `blood run rakt.bench -- --metal` on an Apple Silicon desktop to check the same choices in [indexed Metal draws](../examples/consumer/prism/ridge_gpu.blood). The vertex buffer stays resident. A separate pass compares each object's ID and another compares reverse depth quantized to 24 bits. Each comparison is byte-exact against the full GPU draw. After two warmup draws the ID pass records 12 paired GPU command times per half in microseconds with alternating order. The report excludes CPU selection, index updates and readback from GPU times.

This is an opt-in CPU selector. An open view can cost more than drawing the original list. Measure the entire frame before enabling it in gameplay. The fixture exercises a CPU depth source and a specific Metal projection. It cannot establish equivalent coverage for arbitrary shaders or multisampling.
