# Physics in three dimensions

[World](../engine/physics_world.blood) · [Queries](../engine/physics_queries.blood) · [Capsule movement](../engine/physics_walk.blood) · [Prism runs](../examples/consumer/prism/physics_lab.blood) · [Benchmark](../bench/physics.blood)

## Run the independent lab

Use Blood 0.0.19 on a committed checkout. Run `blood run rakt.bench` for the shared check or export only the consumer and SDK.

```sh
stage=$(mktemp -d)
git archive HEAD examples/consumer | tar -xf - -C "$stage"
root="$stage/examples/consumer"
git archive HEAD LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal | tar -xf - -C "$root/kit"
cd "$root"
blood check
blood test
blood run prism.physics_lab
```

Each route advances 240 physics ticks in two seconds. The 24 Hz run saves a full ordered tick sequence. The 60 Hz, 144 Hz and irregular presentation schedules compare all 720 subsequent samples against that reference, including body transforms and velocities, contact events, chain bodies and the three capsules. The irregular schedule repeats frame intervals of 1, 29, 3, 45 and 22 ms. This is a headless replay. No GPU timing is involved.

| Fixture | Independent check and acceptance limit |
| --- | --- |
| Impact | A 1 kg ball travels at 1,200 m/s between two 4 cm walls. Its centre reverses at ±1.88 m. A filtered wall lies in the path. Require 638 alternating contacts per route, zero missed ticks and kinetic energy drift below 0.000001 J. |
| Chain | Two 1 kg spheres hang from a fixed anchor on two 1 m distance joints. Bound the maximum length error below 0.000001 m and absolute mechanical energy change from 54.936 J below 0.20 J. |
| Steps | An upright capsule climbs three 15 cm risers. Check the 45 cm rise, a 30 cm rise on a 1-in-4 slope and 1 m of platform carry. Bound height and carry errors below 0.000001 m. |
| Penetration | Require less than 0.000001 m of measured penetration across the ball and capsules, checking the analytic wall bound, solved impacts and post-move shape probes. |
| Query | Cast 12,800 rays across 1,024 separated bodies. Every ray must hit the expected ID at fraction 0.4375, visiting one interval and testing one candidate. Bound p99 below or equal to 1 ms per ray. |

The JSON `queries` reports nearest-rank p50, p95 and p99 of 100 batch means in ns. Each batch times 128 rays and their checks, excluding index construction. `routes[].simulation_ns` includes tick validation and debug snapshot collection, excluding JSON serialization and comparison. `routes[].bounds` reports maxima and counts. `routes[].last` includes sphere orientation, contact points, normals, impulse magnitudes and capsule positions for inspection.

## Use rakt.physics

1. Create a `World`. Insert a slice of `Body` values with unique positive IDs. Units are metres, kilograms and seconds, with Y up. `inverse_mass` is positive for dynamic solid spheres. Zero makes a fixed or linearly driven sphere or box. A box has positive half extents, zero radius and optional tilt around Z in radians. A sphere uses positive radius and zero half extents.
2. Use `Filter` on bodies and queries. Both layer-mask intersections must be nonzero. `ray` takes an origin and finite displacement. `sweep` takes an upright `Capsule`, displacement and optional ignored body ID (zero means none). Use zero segment half-length for a sphere. `overlap` tests the starting shape. Hits carry a segment fraction, target ID, surface normal, point and penetration. Equal fractions prefer the lower stable ID. Static queries see the last completed tick.
3. Call `due(mut clock,elapsed_ns)` once per render interval up to one second. Advance `step(mut world,gravity)` that many times. Each fixed step is 1/120 s. Gravity is an acceleration vector. An empty result means success. On failure the old world is intact. `impulse` accepts a world-space impulse and offset from the mass centre and wakes a sleeping sphere. `attach` connects two centres by a distance joint.
4. After each successful tick, inspect `contacts`, `costs`, `debug_shapes` and `debug_joints`. Contact events describe the most recent tick in resolution order. They include resting impulses while awake. A contacted sphere sleeps after 30 quiet ticks. Reported mechanical energy includes dynamic translation, spin and potential in the given uniform gravity field.
5. Call `walk(world,mut walker,delta)` once per tick after advancing the supports. Seed the ground ID with an actual support or use a zero-motion probe. The upright segment's half-length excludes both round caps. The walker carries the support velocity, sweeps and slides, tries a clearance-checked step, then snaps down to walkable normals. The caller supplies desired displacement, gravity or jumping and owns the returned capsule. It does not push dynamic bodies.

## Boxes, capsules, hulls and terrain

[Shapes](../engine/physics_solid.blood) · [Contacts](../engine/physics_contact.blood) · [Tumble](../examples/consumer/prism/tumble.blood)

Register a shape once, then use its ID in any number of bodies. A body with a shape leaves `radius`, `half` and `tilt` at zero and uses `rotation`.

| Call | Shape |
| --- | --- |
| `box(mut w,half)` | A box that can move and rotate |
| `capsule(mut w,half,radius)` | A rounded cylinder along local Y. `half` excludes the caps |
| `hull(mut w,points)` | A convex hull of 4 to 24 corner points |
| `mesh(mut w,corners,triangles,materials)` | Static, one-sided triangles with one optional material each |
| `heightfield(mut w,columns,rows,spacing,heights)` | Static terrain centred on the body |

- Each call returns a `Shape` with its ID, volume and centre of mass. Mass and inertia use uniform density. Put the body at your model origin plus the rotated `offset`, because `center` is the centre of mass.
- Set `inverse_mass` above zero to let a convex shape move. Meshes must stay fixed. A body whose centre is behind a face passes out of the mesh.
- Set `trigger` to report contact without pushing. Trigger events appear in `contacts` every tick with zero impulse. Sweeps and rays pass through triggers.
- `contacts` and `Hit` carry the surface `material` and a one-based triangle in `part`. A part of zero means a convex shape.
- `sweep_shape` casts any convex shape at a fixed rotation. `sweep`, `ray`, `overlap` and `walk` also hit the new shapes.

Any world with a moving shape, a trigger or a link uses the crowd solver below. Two shapes share up to four contact points. Crossed edges use the closest points of both edges. Contacts on a shared edge of flat or concave triangles belong to the neighbouring face, so rolling bodies do not catch on seams.

![Crates, capsules and wedges come to rest on a hillside beside a stack of ten crates](evidence/tumble-10.png)

[Watch twelve seconds](evidence/tumble.mp4). The **Rigid shapes** row runs this scene at 24, 60 and 144 presented frames per second. It requires identical bodies at every rate, less than 3 cm of drift in a stack of ten crates, every loose shape above the hillside and overlap below 5 cm. These images come from the CPU inspection renderer. Run it in an exported SDK with `blood run prism.tumble --release`.

The root tests also stand ten crates for five seconds, roll a capsule over triangle seams without gaining energy, and fire a spinning hull at a 1 cm wall at up to 1,920 m/s. Shapes do not rotate during a cast. Fast spin is covered by a wider contact search, not a swept rotation.

## Hinges, sliders, motors and breakable joints

[Links](../engine/physics_links.blood) · [Dockyard](../examples/consumer/prism/dockyard.blood)

Call `connect(mut w,link)` on two bodies already in their joined pose. That pose is position zero for a hinge. Anchors are measured from each centre of mass and axes are unit vectors, both in body coordinates. A moving body needs a registered shape.

| Kind | Leaves free | Position |
| --- | --- | --- |
| `Ball` | All rotation | None |
| `Hinge` | Rotation about `axis_b` | Angle of A from B in radians, within half a turn each way |
| `Slider` | Travel along `axis_b` | Distance of A along the axis from B's anchor in metres |
| `Fixed` | Nothing | None |
| `Spring` | Everything, pulled towards `rest` | Distance between anchors in metres |

- Set `limited`, `low` and `high` to stop a hinge or slider. Hinge limits must stay inside ±3 radians.
- Set `speed` and `strength` to run a motor. Strength caps its torque in newton metres or its force in newtons, so an obstacle can stall it. Change both later with `drive`. A strength of zero lets the joint move freely.
- Set `breaks` in newtons to break a joint when its anchor carries more. `snaps` reports each broken link once, in the tick it broke. `disconnect` removes one on purpose.
- `links` returns position, anchor error, force and motor effort for every joint. Joined bodies ignore each other unless `collide` is set.
- `snapshot` saves bodies, joints and solver memory as JSON. Register the same shapes in the same order, then call `restore`. A resumed world repeats the original exactly in the tests. A failed restore changes nothing.

A world with links takes four substeps per tick, which keeps a heavy load from stretching a light chain. `contacts` still reports each touching pair once per tick with its summed impulse.

| Swinging | After |
| --- | --- |
| ![A crane load swings towards a stack of crates](evidence/dockyard-1.png) | ![Crates scattered, the door swung round and the chain broken](evidence/dockyard-7.png) |

[Watch eight seconds](evidence/dockyard.mp4). The **Joints and motors** row runs this scene at three render rates, then saves at tick 300 and resumes in a new world. It bounds anchor error below 1 cm, hinge overshoot below 0.01 radians and any one-step energy gain below 10 J, and requires the chain to break once at its weak link. These images come from the CPU inspection renderer. Run it in an exported SDK with `blood run prism.dockyard --release`.

Heavy loads on much lighter links remain the hardest case. The root test hangs 20 kg from seven links of 2 kg each and allows 1 cm of error. When the 50 kg crane load strikes the stack, joint and contact forces compete and one step can gain a few joules. Free swings do not gain energy.

## Solver and limits

The broad phase sorts swept AABBs by their X minimum and uses prefix maxima to skip disjoint ranges. Y and Z bounds and bilateral filters precede narrow-phase tests. Candidate counts depend on overlap. A dense pile can approach a full scan. The index is rebuilt during impact resolution.

Casts use conservative advancement against the target's relative motion. A sphere or an upright capsule tests closest points against a sphere or a box in box-local space. The solver advances to the earliest impact, applies restitution and a friction impulse with solid-sphere inertia, then integrates the remaining time. Spin updates a normalized quaternion. The iteration cap is 48 per cast and 64 impact searches per tick. If a small world uses all 64 searches, that partial flight is discarded and the same step is solved as a crowd.

### Crowds

A world with more than 32 movable bodies solves all of its contacts together. [The crowd solver](../engine/physics_crowd.blood) gathers neighbouring pairs, starts from the previous step's impulses and makes twelve passes over normal and friction impulses. It alternates direction on each pass, which keeps tall stacks still, then corrects overlap beyond 2 mm. Work grows with neighbouring pairs, and a large contact count cannot reject a step.

Bodies are held behind the separating plane of any surface they could reach in the step, so fast bodies cannot cross a thin box. A body passing close to a sharp corner can stop early. Touching or linked bodies sleep together after half a second below 3 cm/s, and wake together when a neighbour moves or support is lost. Contact removes spin from spheres and capsules at 1.5 per second to model rolling resistance. Contacts are resolved together, so ordered chains of elastic impacts are less exact than in a small world. Keep a precise impact experiment in its own world of 32 or fewer movable bodies.

[![Three hundred spheres, stuck before and settled after](evidence/physics-crowd.png)](evidence/physics-crowd.mp4)

The [recording](evidence/physics-crowd.mp4) plots the positions that a870a58 and the crowd solver reported for the same 300 spheres. The earlier solver stops at tick 46.

The **3D physics** row drops 64, 1,000 and 5,000 spheres into walled yards for 360 steps. It requires every step to advance, overlap below 2 cm and all 64 bodies asleep. Read `crowds` for step times, contacts and heap allocations per step.

Jointed worlds take four substeps. Each uses 16 rounds of mass-weighted distance projection and radial velocity correction. Corrections are swept against other bodies. This iterative scheme dissipates energy. These older centre-distance joints are separate from the links above. There is no vehicle model. A plain `half` box is a fixed-orientation support. Moving supports translate at constant velocity. There is no claim of bit-identical cross-platform arithmetic. Existing 2D trigger masks and one-dimensional drop fixtures remain independent.
