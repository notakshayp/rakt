# Quay lighting

[Light and contact queries](../engine/lighting.blood) · [Software capture](../engine/lighting_capture.blood) · [Standalone quay](../examples/consumer/prism/quay_lights.blood)

The game places a lamp with an eight-metre range at the camera origin, a warm sun, a post, two water levels, a deck, a sliding shade and a ridge 44 metres away. For the reproducible test run `blood run rakt.bench` on a committed checkout with Blood 0.0.19. Alternatively [export Prism](entities.md) and run `blood run prism.quay_lights`. The tilted camera and both reflection images are in `prism-results/quay`.

## Supply content

Use `rakt.lighting.put` to add a set of triangles with a stable nonzero surface ID, linear RGB reflectance and a shadow flag. Replacing a surface with that ID changes its resident chunk while keeping the same slot. The CPU path retains double-precision triangles for shading. The index count and resident byte report come from the packed mesh.

Pass directional lights with a nonzero direction pointing along the emitted rays. Add an origin and a positive range for a local light. The default cone is omnidirectional. Specify inner and outer cosines to narrow it. Inside the range, inverse-square falloff uses a 10 cm minimum distance, a smooth cone and a squared range window. Outside the cone or at the range limit the source supplies no light. Contact rays test the entire scene and stop at the local emitter. This includes geometry that the main camera cannot see.

Set the ambient term, a positive exposure multiplier, and an independent ID, height and roughness per reflector. The engine builds a new [resident visibility list](visibility.md#resident-chunks) for each view. It reflects the camera basis, clips crossing triangles to the original camera side of the plane and preserves stable game IDs. Diffuse HDR light accumulates in linear space. Each channel uses a soft shoulder and square-root display transform. A rough surface applies a cross-shaped neighborhood filter to the displayed reflection colors. Picking and depth stay sharp.

## Inspect the result

The software reference renders 320 × 180. It supports up to 32 lights and eight mirrors. Each target holds a four-byte color, four-byte ID and eight-byte reciprocal depth per pixel. The three targets and one reusable color scratch allocation require 2,995,200 logical bytes. The game rejects a budget smaller by one byte. This excludes scene geometry, per-triangle metadata, allocator overhead and any reference captures retained by the game.

- Compare camera and both mirror buffers against full, unculled geometry before and after the tilt, then with the shade moved. All nine comparisons cover color, depth and IDs.
- Compare the camera with the lamp switched off. Every visible ridge pixel must stay unchanged and some nearby deck pixels must change.
- Check the post disappears from the camera and survives both mirror lists. A second marker belongs only in the lower mirror. The high surface changes color samples through its roughness filter.
- Compare deck pixels that remain visible with the blocker at both positions. Inspect the three per-view timings, covered samples, contact shadow samples and filtered pixels.

The trace uses monotonic CPU nanoseconds. This small-scene reference tests triangle contacts directly, so shading work scales with pixels, lights and caster count. It reuses the public scene chunk format and per-view projections. It does not time a Metal lighting pass.
