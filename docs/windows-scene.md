# The coast scene for Windows

[Headland](../examples/windows/headland) is a separate game package that a Windows backend can draw, dispatch and check against. It holds the rescue course of [Last Light](last-light.md), a three-pass coast scene, two compute workloads and the reviewed HLSL for all of them. It imports only public `rakt` interfaces.

The standalone package computes the CPU reference and reports `"executed":false` and `"device_status":"skipped_cpu_reference_only"`. On Windows, [wincheck](../examples/consumer/wincheck) runs the matching graphics and compute passes on Direct3D 12. See the [device checks](windows.md#check-it).

## Run it

Stage the package beside an exported SDK, as for the [render graph](render-graph.md). Use Blood 0.0.19 and a committed checkout.

```sh
set -e
stage=$(mktemp -d)
git archive HEAD examples/windows examples/consumer/kit | tar -xf - -C "$stage"
game="$stage/examples/windows"
cp -R "$stage/examples/consumer/kit" "$game/kit"
git archive HEAD LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal platform/graph.blood | tar -xf - -C "$game/kit"
cd "$game"
blood check
blood test
blood run headland.main
```

The last command prints one JSON line and writes no files. It exits with 0 when every check held, 1 when `faults` names a failure, 2 for an unknown option and 3 when it cannot print.

| Option | Effect |
| --- | --- |
| `--fixtures DIR` | Also write `departure-320.png`, `pre-rescue-320.png`, `rescued-320.png`, `night-320.png`, `rescued-720.png` and `instances-320.png` |
| `--emit-shaders DIR` | Also write the six `.hlsl` files for a shader compiler |
| `--scale-check` | Also select from 100,000 instances in all three views |

`deterministic` holds poses, digests, counts, sizes and pixel probes. `deterministic_digest` is the BLAKE3 hash of that object, so two machines can compare one value for the same options. `timing` holds wall-clock nanoseconds and stays outside the digest.

## Controls

[The simulation](../examples/windows/headland/world.blood) advances in ticks of 1/60 s. A host maps its keys to `rakt.core.Input` and two flags, then calls `step`.

| Action | Input | Suggested key |
| --- | --- | --- |
| Throttle, reverse | `up`, `down` | W, S |
| Steer | `left`, `right` | A, D |
| Signal the buoy within 6 m | `start` | Space |
| Sunset or night | `toggle_night` | N |
| Restart | `reset` | R |
| Look, center the view | `look`, `recenter` | Arrows or drag, C |

- `start`, `toggle_night` and `reset` act once per press. They can stay set for many ticks, also while a host catches up. A new press needs one tick with the key up.
- A reset restores tick 0, the pose, the sunset, the view and the waiting buoy. A key held through it does not count as a new press. The host drops its own clock debt when `reset_done` is set.
- Call `release` when the window loses focus.
- Looking never steers. Pass `look_yaw` and `look_pitch` of the state to `scene_frame`.

`pilot` plays the recorded route. All six poses equal [the evidence of Last Light](evidence/signal-route.json), with the rescue on tick 390. Two controls must fail: without the signal the buoy keeps its red lamp, and without steering the boat misses the buoy.

## The picture

`scene_frame(state,scale,look_yaw,look_pitch)` returns a graph, its layers and a camera for `rakt.graph`. Scale 1 is 320 × 180 and scale 4 is 1280 × 720.

| Pass | Declared | Draws |
| ---: | --- | --- |
| 13 | last | Sky, sun or moon, and the sea |
| 47 | second | Buoy, lighthouse, house and rocks |
| 82 | first | The coast and its pines, far behind pass 47 |

The far coast draws last. It overlaps the buoy and the lighthouse on the screen, so a backend that loses the depth between passes paints over them. The report counts those pixels as `hidden_ridge_pixels`.

The comparison allows no difference in any pixel. [Meshes](../examples/windows/headland/mesh.blood) are therefore built for one view. Each corner is rounded in pixels so that no edge can pass through a pixel center, then moved back into the world. A device and the CPU cover the same pixels even though their rules for ties differ. No triangle reaches the border of the picture either. A device may cut a triangle there and round the new corners to 1/256 pixel, as Microsoft's software rasterizer WARP does, while others cut far outside. That moves a long edge by enough to lose a pixel. The builder therefore ends each mesh between the border and the first pixel centers, with corners that keep every edge off a center, so there is nothing left to cut.

`coverage` in the report repeats the vertex shader in float32 with the subpixel and edge rules of D3D12, and measures the room that is left:

- `clipped` counts triangles that reach the border and has to be 0.
- `ties` counts pixel centers on an edge and has to be 0.
- `drift_px` is how far a corner lies from its intended place. It has to stay below 1/512 pixel.
- `depth_step` is the smallest relative depth between two colors at one pixel. It has to exceed 0.00001.

This is arithmetic on the CPU. It predicts an exact match and does not replace one.

A frame stays below 8,000 triangles and 512 KiB. `profile_inspection` shows how a baseline D3D12 profile replaces optional features. `scene_preflight` checks the target budget and the named gaps of a scene with shadow and mirror passes.

## Compute workloads

[Both workloads](../examples/windows/headland/compute.blood) come as packed bytes with constants padded to 256 bytes.

| Workload | Size | Dispatch | Output |
| --- | --- | --- | ---: |
| `instance_workload(4096,4096,view)` | 4,096 instances, three levels of detail | 64 × 1 × 1 | 200,704 B |
| `instance_workload(100000,100000,view)` | 100,000 instances | 1,563 × 1 × 1 | 4,800,512 B |
| `frustum_standard_workload(1000,view)` | 1,000 slots, slot 500 removed | 16 × 1 × 1 | 4,000 B |
| `frustum_edge_workload()` | Five boxes on the near and far planes | 1 × 1 × 1 | 20 B |

View 0 is the camera, 1 its mirror and 2 a light.

For [instances](instances.md), copy `indirect_init_bytes` into the output before every dispatch. Give the whole readback to `verify_instances_readback`. It returns an empty text or the reason. The order of members within a level is free. `instance_raster_reference` supplies a view whose instanced picture can be compared exactly at 320 × 180.

For the [draw list](draw-list.md), fill every output word with the sentinel value `2` before **each** dispatch (both the culled pass and the zero-plane unculled control), so an unwritten slot shows even when reusing the buffer. Dispatch once with `numbers_cbv_bytes` and once with `zero_plane_cbv_bytes`, which culls nothing. `verify_frustum_readback` checks both masks, including the exact identity of any allowed boundary slot (`expected_candidates`). The edge workload expects slot `3` alone as the extra slot (`[0, 1, 1, 1, 0]` vs CPU `[0, 1, 1, 0, 0]`). In float32 that box lies on the far plane, and the shader keeps it on purpose.

`instance_cpu_buffer` and `simulate_frustum_gpu_mask` follow the shaders over the same bytes. They check offsets and number ranges before a device exists.

## Shaders

`hlsl_sources` returns six stages. Each has the entry point `main`.

| File | Source |
| --- | --- |
| `graph-vs.hlsl`, `graph-ps.hlsl` | `rakt.graph.draw_stages` |
| `frustum-cs.hlsl` | `rakt.shade.write` with the draw-list kernel |
| `instances-cs.hlsl`, `instances-vs.hlsl`, `instances-ps.hlsl` | [Reviewed HLSL](../examples/windows/headland/shaders.blood), the counterpart of the [Metal source](../platform/instances.metal) |

`examples/windows/headland` keeps no `.hlsl` files. Emit them into a build directory.

The instance draw uses the index buffer of the input assembler, while the graph draw reads its indices in the vertex shader. Depth is reversed: clear to 0 and keep the greater value. Draw without face culling. `instances-ps.hlsl` rounds each shaded channel in integer arithmetic (`(c * v.shade + 127u) / 255u`) before dividing by `255.0f` so D3D12's 0.6 ULP float-to-UNORM8 conversion tolerance matches the CPU byte exactly on hardware GPUs.

## Check a device picture

1. Copy the BGRA8 target into a readback buffer with rows of `row_pitch(width)` bytes.
2. Pass the bytes to `readback_pixels`. D3D12 stores the top row first and a `rakt.graph.Frame` the bottom row first, so this turns the picture over.
3. Compare with `verify_graph_readback`. It accepts only equal passes and equal pixels.
4. If that fails, `landmark_probes` helps to find out why. A picture that is upside down or has red and blue exchanged fails at a named landmark.

## Limits

- The `headland` package itself runs on the CPU only (`"executed":false`). Native D3D12 execution, Win32 windowing/input and WinMM sound live in separate platform/host packages.
- Scene pixel comparisons stay strict (`tolerance = 0.0`) on hardware and on WARP. The rule for the border assumes that no edge spans the whole height of the picture. Nothing in this scene is that tall, and `ties` would count such an edge.
- The simulation matches Last Light. The Headland 3-pass mesh picture is a separate public-contract fixture; Last Light renders its sea and coast in a procedural shader with separate [HLSL](../games/signal/signal.hlsl) and [Metal](../games/signal/signal.metal) implementations.
- Exact comparison covers the graph scene at integer scales and the instance reference at 320 × 180. The larger instance workloads are audited by membership and not by pixels.
