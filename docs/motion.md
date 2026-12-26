# Skeletal animation and contacts

To choose and blend clips by data, see [animation graphs](animation-graph.md).

[Graph](../engine/motion_graph.blood) · [Pose and skinning](../engine/motion_pose.blood) · [IK](../engine/motion_ik.blood) · [Original clips](../examples/consumer/prism/courier.json) · [Independent game](../examples/consumer/prism/courier.blood)

The Prism courier turns 90 degrees, sprints 2.4 m uphill, jumps forward one metre, lands and reaches for a fixed grip. The portable test measures actual 3D joint and vertex positions. It requires no window or bundled game.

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
```

The JSON `poses` array includes five samples from the diagnostic pass. For each, inspect the chosen clip and phase, number of candidate comparisons, markers, world root, 15 world joints and one skinned vertex. `crowds` contains a separate measured run for each size.

| Ticks at 60 Hz | Action | Independent observation |
| --- | --- | --- |
| 1–12 | Turn | Final facing rotates forward to +X. Both feet stay anchored. |
| 13–36 | Sprint | Five trajectory and pose comparisons select clip 2 over the slower clip 7. The upper body uses layer 6. Root X reaches 2.4 m and height reaches 0.48 m on the 1-in-5 incline. |
| 37–54 | Jump | A physics body supplies root height and partial torso rotation. The first solver contact must coincide with the landing marker at tick 54. |
| 55–60 | Land | Restore the authored crouch and keep both soles on the surface. |
| 61–72 | Reach | The hand must come within 1 mm of the fixed grip for the first time at tick 68 and remain there. |

Markers are reported as `tick * 100 + code` in this game. Codes 11, 12 and 13 plant the left, right or both feet. Codes 14, 15 and 16 mark takeoff, touchdown and grip. Every actor must emit the same eleven markers in order. The sphere's [physics response](../examples/consumer/prism/courier_contact.blood) is simulated once in the moving ground frame at 120 Hz, then shared across all lanes. Each root and foot uses actual world ray hits against the tilted support. The hand target and all gameplay decisions belong to Prism.

## Public rakt.motion interface

- Decode the `Library` JSON format with `compile(raw,target,stride_scale)`. Joints use stable positive roles, a one-based parent or zero for a root, and metre offsets in aligned bind axes. Parents precede children. Tracks store local unit quaternions. The importer checks roles, direct parent compatibility, sorted key times, bounded marker times and full root coverage. Target limb lengths replace the source proportions. Root translations receive the stride multiplier. Clips and target rigs are limited to 128 and 256 respectively, with a 1 MiB input limit.
- Create a `player`, select a `Choice` or call `choose` with the motion group, desired clip-space displacement and yaw change per tick, and a comparison budget from 1 to 128. Search covers clip starts first, then successive four-tick phases. It scores trajectory error and quaternion similarity against the current local pose. Equal scores retain the first candidate in import order.
- Use `transition` to capture outgoing local rotations, then `advance` once per game tick. Translation and yaw deltas accumulate in the character's facing frame. Transitions blend normalized shortest-arc rotations. The caller selects the next clip when one ends. A per-character visual cadence of 1–16 holds local rotations between samples, except at entry, markers and the final frame. Root movement and markers remain authoritative on every tick.
- Apply `layer` to a pose copy for a weighted override of only the source tracks. Use `world` to evaluate the hierarchy and `skin` for two-weight linear blend skinning using reference transforms. The API returns positions and normals. The courier skins 84 vertices of its joint ribbons per actor per tick.
- For `reach` and `foot`, use zero-based joint indices for a direct two-link chain and supply a world-space pole. The analytic solver clamps targets at both reach limits without changing bone lengths. The result reports residual error and whether it clamped. A foot support includes a point, normal and collider ID. Keep the support point pinned until release and move it with the supporting surface when needed.
- For physics handoff, `simulated` converts root and body world rotations to parent-relative rotations, preserving rig offsets. `handoff` blends root translation and facing with one weight and joint rotations with a per-joint mask. The simulation caller retains ownership of collision, limits and recovery.

## Measurement limits

Each crowd runs 72 ticks. Actors 1–8 sample every tick, actors 9–32 every second tick and the rest every fourth tick, with forced contact updates. The reported nearest-rank p50, p95 and p99 nanoseconds cover the entire crowd update including root motion, pose sampling, layers, terrain casts, IK, CPU skinning and error checks. They exclude decoding, preparing the shared jump response and serializing diagnostics. These are measured costs, with no real-time budget claim.

`limits.slide_m` is the largest measured displacement of a solved ankle between consecutive ticks of one plant. `foot_m` and `grip_m` are maximum distances to their fixed targets. `penetration_m` measures ankle depth below the ray surface. The [suite](../bench/motion.blood) bounds each by 1 mm and checks a reduced evaluation count at crowd scale. These tests use aligned bind axes and original JSON tracks. They do not test arbitrary third-party rig conventions, a GPU skinning path or a full-body ragdoll.
