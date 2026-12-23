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
