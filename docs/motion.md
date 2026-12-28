# Skeletal animation and contacts

To choose and blend clips by data, see [animation graphs](animation-graph.md).

[Graph](../engine/motion_graph.blood) · [Pose and skinning](../engine/motion_pose.blood) · [IK](../engine/motion_ik.blood) · [Original clips](../examples/consumer/prism/courier.json) · [Independent game](../examples/consumer/prism/courier.blood)

The Prism courier turns 90 degrees, sprints 2.4 m uphill, jumps forward one metre, lands and reaches for a fixed grip. The [route file](../examples/consumer/prism/courier-plan.json) sets transitions, fades and a layer for the upper body. The game still chooses the sprint, controls the jump and plants the feet and hand. The portable test measures actual 3D joint and vertex positions. It requires no window or bundled game.

[![The Prism courier takes hold of the handle at sunset](evidence/courier-reach.png)](evidence/courier.mp4)

[Watch the four camera angles](evidence/courier.mp4) · Offline CPU render, 1280 × 720. Each angle replays the same 72 ticks at 24 frames per second, 40% of the original speed.

## Reproduce

Run `blood run rakt.bench` at a committed revision or isolate the consumer with Blood 0.0.19.

```sh
stage=$(mktemp -d)
git archive HEAD examples/consumer | tar -xf - -C "$stage"
root="$stage/examples/consumer"
git archive HEAD LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal | tar -xf - -C "$root/kit"
cd "$root"
blood check
blood test
blood build prism.courier -o courier
./courier prism/courier.json
./courier prism/courier.json prism/courier-plan.json --proof
./courier prism/courier.json prism/courier-plan.json --gallery
```

The first run prints a JSON report. The `poses` array includes five samples from the diagnostic pass. For each, inspect the chosen clip and phase, number of candidate comparisons, markers, world root, 15 world joints and one skinned vertex. `crowds` contains a separate measured run for each size. The optional second argument names the plan. By default the example reads `prism/courier-plan.json`.

The second command compares the chart with the [original player](../examples/consumer/prism/courier_proof.blood) without timing or rendering. It checks every rotation, root transform, selection, frame, sampling decision and marker on all 72 ticks for each of three sampling rates. Here is the Linux x86-64 output with Blood 0.0.19.

```json
{"samples":216,"markers":33,"changes":15,"states":["1 turn","13 sprint","37 jump","55 land","61 reach"],"control_tick":13}
```

The third command renders the [pier](../examples/consumer/prism/courier_pier.blood) and [clothing](../examples/consumer/prism/courier_outfit.blood) with the public CPU rasterizer, after solving terrain and hand contact. It compares all 15 world joints at each tick and writes six pictures under `prism-results/courier`. The cameras stay fixed within each pair. The first pair must agree. In the second, the control changes a single rule, delaying the sprint by one tick. The suite decodes the PNGs to recount the differing pixels.

| Original player, tick 45 | Chart, tick 45 |
| --- | --- |
| ![Original jump](evidence/courier-before.png) | ![Same jump from the route file](evidence/courier-after.png) |

| Deliberate delay, tick 13 | Correct sprint, tick 13 |
| --- | --- |
| ![The courier has not taken the first step](evidence/courier-delayed.png) | ![The first step on time](evidence/courier-sprint.png) |

```json
{"poses":72,"width":1280,"height":720,"before_after_pixels":0,"delay_pixels":139128,"frames":0}
```

To reproduce the film, use a release build and encode all 288 CPU frames in order.
There are 268 distinct PNGs across the four cameras. In each view ticks 54
and 60 share a pose and the hand stays on the grip from 68 through 72. The
four comparisons below use zero-based frame numbers and check one still per
camera before compression. The times in the crowd report exclude the gallery
and movie.

```sh
blood build prism.courier -o courier --release
./courier prism/courier.json prism/courier-plan.json --film
shots=prism-results/courier
cmp "$shots/frame-44.png" "$shots/after.png"
cmp "$shots/frame-84.png" "$shots/sprint.png"
cmp "$shots/frame-168.png" "$shots/run.png"
cmp "$shots/frame-283.png" "$shots/reach.png"
ffmpeg -framerate 24 -i prism-results/courier/frame-%d.png \
  -vf 'scale=in_range=full:out_range=tv:out_color_matrix=bt709' \
  -c:v libx264 -preset slow -threads 2 -crf 22 -pix_fmt yuv420p \
  -colorspace bt709 -color_primaries bt709 -color_trc bt709 \
  -movflags +faststart -an courier.mp4
```

| Ticks at 60 Hz | Action | Independent observation |
| --- | --- | --- |
| 1–12 | Turn | Final facing rotates forward to +X. Both feet stay anchored. |
| 13–36 | Sprint | Five trajectory and pose comparisons select clip 2 over the slower clip 7. The upper body uses layer 6. Root X reaches 2.4 m and height reaches 0.48 m on the 1-in-5 incline. |
| 37–54 | Jump | A physics body supplies root height and partial torso rotation. The first solver contact must coincide with the landing marker at tick 54. |
| 55–60 | Land | Restore the authored crouch and keep both soles on the surface. |
| 61–72 | Reach | The hand must come within 1 mm of the fixed grip for the first time at tick 68 and remain there. |

Markers are reported as `tick * 100 + code` in this game. Codes 11, 12 and 13 plant the left, right or both feet. Codes 14, 15 and 16 mark takeoff, touchdown and grip. Every actor must emit the same eleven markers in order. The sphere's [physics response](../examples/consumer/prism/courier_contact.blood) is simulated once in the moving ground frame at 120 Hz, then shared across all lanes. Each root and foot uses actual world ray hits against the tilted support. The hand target and all gameplay decisions belong to Prism.

## Public rakt.motion interface

- Use `chart` and `step` to play the [route](animation-graph.md). A `pose_only` fade keeps the last rotations as its starting point while the new clip moves at full speed. Without that choice a three-tick fade would shorten the measured run. `playhead` provides the leading clip, frame and completion flag without allocating a detailed trace. The courier uses that clock to sample flight. The outer `live` layer carries the pack at full cadence even when the base pose is held.
- Decode the `Library` JSON format with `compile(raw,target,stride_scale)`. Joints use stable positive roles, a one-based parent or zero for a root, and metre offsets in aligned bind axes. Parents precede children. Tracks store local unit quaternions. The importer checks roles, direct parent compatibility, sorted key times, bounded marker times and full root coverage. Target limb lengths replace the source proportions. Root translations receive the stride multiplier. Clips and target rigs are limited to 128 and 256 respectively, with a 1 MiB input limit.
- Create a `player`, select a `Choice` or call `choose` with the motion group, desired clip-space displacement and yaw change per tick, and a comparison budget from 1 to 128. Search covers clip starts first, then successive four-tick phases. It scores trajectory error and quaternion similarity against the current local pose. Equal scores retain the first candidate in import order.
- Use `transition` to capture outgoing local rotations, then `advance` once per game tick. Translation and yaw deltas accumulate in the character's facing frame. Transitions blend normalized shortest-arc rotations. The caller selects the next clip when one ends. A per-character visual cadence of 1–16 holds local rotations between samples, except at entry, markers and the final frame. Root movement and markers remain authoritative on every tick.
- Apply `layer` to a pose copy for a weighted override of only the source tracks. Use `world` to evaluate the hierarchy and `skin` for two-weight linear blend skinning using reference transforms. The API returns positions and normals. The courier skins 84 vertices of its joint ribbons per actor per tick.
- For `reach` and `foot`, use zero-based joint indices for a direct two-link chain and supply a world-space pole. The analytic solver clamps targets at both reach limits without changing bone lengths. The result reports residual error and whether it clamped. A foot support includes a point, normal and collider ID. Keep the support point pinned until release and move it with the supporting surface when needed.
- For physics handoff, `simulated` converts root and body world rotations to parent-relative rotations, preserving rig offsets. `handoff` blends root translation and facing with one weight and joint rotations with a per-joint mask. The simulation caller retains ownership of collision, limits and recovery.

## Limits

Each crowd runs 72 ticks. Actors 1–8 sample every tick, actors 9–32 every second tick and the rest every fourth tick, with forced contact updates. The reported nearest-rank p50, p95 and p99 nanoseconds cover the entire crowd update including root motion, pose sampling, layers, terrain casts, IK, CPU skinning and error checks. They exclude decoding, preparing the shared jump response and serializing diagnostics. These are measured costs, with no real-time budget claim.

`limits.slide_m` is the largest measured displacement of a solved ankle between consecutive ticks of one plant. `foot_m` and `grip_m` are maximum distances to their fixed targets. `penetration_m` measures ankle depth below the ray surface. The [suite](../bench/motion.blood) bounds each by 1 mm and checks a reduced evaluation count at crowd scale. These tests use aligned bind axes and original JSON tracks. They do not test arbitrary third-party rig conventions, a GPU skinning path or a full-body ragdoll.

The gallery uses the original short clips on a stylized adult. It attaches pieces of geometry to the solved joints, uses the close-up fabric and skin highlights, and shades the wet deck and distant port in Blood. The pier, clothing, lighting and original character were created for this example under the repository's MIT license. The gallery does not simulate garment collisions, test individual finger motion, or measure a live frame rate. The palm and ankle limits apply to the solved joints. The silhouette can differ from those contact points. No Mac or graphics card was used for these pictures.
