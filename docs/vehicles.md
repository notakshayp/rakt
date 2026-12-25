# Vehicles

[Model](../engine/vehicles.blood) · [Example trip](../examples/consumer/prism/expedition.blood) · [Check](../bench/expedition.blood)

`rakt.vehicles` drives a body in the [physics world](physics.md). One `Craft` can have wheels, floats, propellers and wings in any mix, so cars, boats, planes and seaplanes share the same code.

![A car on ice, a boat on a wake, and a plane climbing and landing](evidence/vehicles.png)

These are CPU inspection views. Shapes are plain boxes.

## Build one

1. Add a solid body to the physics world. Vehicle space is +X right, +Y up and +Z forward from its centre of mass.
2. Describe the `Craft`. A `Wheel` sets suspension, steering, brakes and its share of the engine. A `Float` is a box that displaces water, so split a hull into several. A `Screw` pushes forward in water or air. A `Wing` lifts along `up`, and `pitch`, `roll` and `yaw` set how far each control bends it.
3. Call `start` once. It refuses values that make no sense.
4. Before every physics tick, call `step` with the controls, the wind and one `Water` height and flow per float. `probes` gives the places to measure.
5. Draw wheels with `rims`. Save `State` with the physics snapshot to continue a run exactly.

```blood
let water:Vec<rakt.vehicles.Water> = []
for p in rakt.vehicles.probes(world,boat) { water.push(.{height:sea(p.x,p.z,time)}) }
let ok = rakt.vehicles.step(mut world,boat,mut state,controls,.{mask:1},wind,water.view_of())
```

Keep the vehicle on its own layer and leave that layer out of the filter, or its wheels will stand on its own body.

## What it models

| Part | Behaviour |
| --- | --- |
| Suspension | Spring, damper and a stiff stop past full travel. The push on a loose object is returned to it. |
| Tyres | Forward and sideways slip share one friction limit, taken from the surface under each wheel. Set it with `rakt.surface.contact`, which lowers it when the surface is wet. |
| Engine | Torque curve, gears and engine braking. The gearbox follows road speed, so spinning tyres do not change gear. |
| Water | Lift from displaced water, and drag that is strong sideways and weak forwards |
| Wings | Lift that grows with angle until the stall, then drops, with drag to match |

## Check it

The **Vehicles** row in the [shared suite](benchmarks.md) runs a one-minute trip with simple scripted drivers. In an exported SDK:

```sh
blood run tripcheck.main --release
```

The whole trip runs at 30, 60 and 144 Hz with uneven frames. The final state, including every wheel and body, was identical.

| Measured | Result |
| --- | ---: |
| Lap of the circuit | 44.9 s |
| Top speed on dry stone, wet stone and ice | 16.6, 12.5 and 5.1 m/s |
| Farthest from the centre line | 2.9 m |
| Wake height and boat movement | 0.44 m and 0.42 m |
| Take-off, highest point and landing speed | 33 m/s, 28.8 m and 1.9 m/s down |
| Cost of one car, boat or plane | 1.6, 1.9 or 1.9 µs a tick |

The scripted driver chooses the speed for each surface, so those speeds are not grip limits. Tests check grip: stopping from 15 m/s on three surfaces stays within -5% and +25% of v²/2µg. They also check that wheel loads equal the weight, that a hull sinks to the depth its mass displaces, and that lift matches the formula. Costs are from one core of a shared Linux x86-64 virtual machine and do not include the physics tick.

## Limits

Tyres creep slowly on a slope instead of locking, less than 0.25 m in four seconds on an 11° hill. The differential is open and there is no anti-roll bar, traction control or tyre heat. A hull does not plane, make its own wake or take on water. Wings do not affect each other. The caller supplies the wake.
