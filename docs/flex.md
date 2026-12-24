# Articulated reactions and cloth

[Angular bodies](../engine/flex_rig.blood) · [Cloth constraints](../engine/flex_cloth.blood) · [Walking and falling](../examples/consumer/prism/reaction.blood) · [Cape course](../examples/consumer/prism/cape.blood)

The independent Prism game attaches bodies and a cape to the [courier skeleton](motion.md). It applies an off-centre impulse during a walk, releases the full rig into a fall, blends back to the input pose and walks a wind-driven cape through a narrow doorway. All four tests use the same public `rakt.flex` API. No game rules live in the solver.

## Reproduce the check

From a committed checkout run `blood run rakt.bench` or export an independent consumer with Blood 0.0.19.

```sh
stage=$(mktemp -d)
git archive HEAD examples/consumer | tar -xf - -C "$stage"
root="$stage/examples/consumer"
git archive HEAD LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal | tar -xf - -C "$root/kit"
cd "$root"
blood check
blood test
blood build prism.cloth_lab -o cloth-lab
./cloth-lab prism/courier.json
```

The command emits JSON for both budgets. Inspect `impact_pose` and `fallen_pose` for the root, facing and 15 local quaternions. In each trial, `walk`, `repeat`, `fall` and `cloth` include solver time in nanoseconds and their maximum errors. Timing excludes serialization, the reference comparison and extra triangle probes. Divide totals by 96, 96, 180 and 192 ticks respectively. The cape average includes ten distant ticks.

| Test | Required observations |
| --- | --- |
| Walk | The same impulse at tick 24 produces 96 identical serialized poses on replay. Right hand deflection exceeds 10 cm while the opposite hand stays within 0.001 mm of animation. |
| Fall | The pelvis drops at least 25 cm, bodies contact the floor and the solver enforces an angular stop. Every joint returns to within 0.001 mm of animation. |
| Both reactions | Maximum cone excess in half-angle cosine units is at most 0.000001. Body sphere penetration stays within 0.1 mm and the maximum per-tick joint displacement stays within 24 cm. |
| Door | The 1.10 m hem clears an 84 cm opening. Check all 81 particle spheres, 384 edge midpoint samples and 128 face centroid samples per tick. Bound clipping by 1 mm, pin error by 0.001 mm and positive stretch by 40%. |
| Stability | A calm control and a wind-driven hem differ by at least 1 mm. The entire cape finishes past Z = 0.20 m. No particle moves more than 12 cm in one tick. |

## Attach and drive a rig

- Call `puppet` with a validated skeleton, one `Part` per joint and a starting pose. Each part has a local centre of mass, sphere radius, mass, cone angle in radians and return and damping rates. Joint origins and lengths follow forward kinematics.
- Apply `strike` using a zero-based joint index and world impulse at the body's centre of mass. Enable root translation for a free fall. For an upper-body reaction leave it disabled and mask only the affected joints.
- Call `react` once per 120 Hz tick with the current animation, collision world, bilateral filter, gravity, root mode, overall blend and per-joint weights. It integrates angular velocity from torque and restoring forces, projects relative rotations into the allowed cones and resolves sphere contacts. Read the mixed pose and `shapes` for rendering or diagnostics. Animated local rotations with zero mask weight still inherit parent transforms.
- Reduce the overall blend to zero before `park`. Parking rejects an active reaction. Once parked, it clears stored impulses and resets to the supplied animated pose. A distant caller can now skip angular simulation until the next reaction.

## Pin a cloth panel

Build a `cloth` from particles, distance edges, triangle faces and skeleton pins. Inputs use metres and kilograms. Each pin maps one particle to a joint-local point. Structural, shear and longer bending edges can have different stiffness. The game supplies the topology. For the courier there are 398 edges, 128 faces and nine pins on the spine.

Call `drape` with current joint transforms, the [physics world](physics.md), gravity, wind velocity and a `Budget`. Face pressure depends on air speed relative to the particles. Each substep sweeps particles, projects distance constraints in alternating order and resolves overlaps. Read `particles` and `faces` for mesh updates. When all pin displacements agree, distant mode follows the shared translation, sweeps for obstacles and clears velocities. Different pin displacements require the active solve.

Both solvers accept 1–16 projection iterations and 1–4 substeps per tick. The benchmark pairs five iterations and one substep with ten iterations and two substeps. Each step reports work counts and errors. The articulated approximation uses a shared translating root, angular bodies with fixed segment lengths and collision spheres. Cloth uses particle contacts. The sampled doorway check cannot guarantee continuous triangle contact. There is no cloth self-collision or two-way transfer of fabric forces to the skeleton.
