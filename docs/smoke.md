# Smoke and fire

[Gas](../engine/smoke.blood) · [Light and detail](../engine/smoke_view.blood) · [Example room](../examples/consumer/prism/smokehouse.blood) · [Check](../bench/smoke.blood)

`rakt.smoke` moves smoke, heat and fuel through the air. Smoke rises, gathers under a ceiling, rolls around moving objects and leaves by a door. Fuel burns where it is hot enough and gives light.

![A fire and a smouldering bin fill a room while a paddle turns, at 2.7, 5.3 and 8 seconds](evidence/smoke-room.png)

The pictures come from the CPU reference at 0.1 m cells. The near wall and ceiling are cut away. They still hold smoke.

## Use it

```blood
let gas = rakt.smoke.create(.{cell_m:0.2,wide:6,high:3,deep:5}) ?? return .None
let report = rakt.smoke.step(mut gas,sources.view_of(),solids.view_of(),walls.view_of(),wind,1.0/30.0) ?? return .None
let gone = rakt.smoke.inside_box(gas,low,high)
```

1. `create` sets the cell size and the domain in bricks of 8 cells. Only bricks near gas are simulated, up to `bricks`.
2. Give every `step` the `Source`, `Solid` and `Wall` lists for that tick. A solid is a box with a speed and spin, and the air beside it follows its surface. A wall has no thickness and blocks whole cell faces, so place walls on multiples of the cell size.
3. `wind` is the air speed outside. Pass `rakt.atmosphere.wind` to share the weather.
4. Read `at` for smoke and heat at a point, `velocity` to push particles or cloth, and `inside_box` for alarms, sight or breathing.
5. Read `ledger`. Held, vented and faded smoke add up to what was added. Gas too thin to see is let go and counted as faded.

`step` refuses input that is not finite and leaves the gas unchanged.

## Draw it

`glow` gives one light that follows the flames. `shade` works out how much light reaches each cell through the smoke. `layer` returns the same `Layer` that [fog and clouds](atmosphere.md) use, so composite all of them front to back with `rakt.atmosphere.composite`. Walls do not shadow the smoke yet.

## Keep the cost down

`ration` fits several volumes into a cell budget. The least important drop to half resolution first, then sleep. `halve` moves the gas to cells twice as large and keeps every gram. Put walls on even cell faces before halving. To sleep a volume, stop stepping it.

`iterations` caps the pressure solve and `tolerance` sets the largest leftover flow in a cell. The brick limit drops the thinnest gas first and reports `starved`.

## Check it

The **Smoke and fire** row in the [shared suite](benchmarks.md) runs a 4.8 by 3.2 by 4.8 m room for five seconds at 0.2 m cells. In an exported SDK:

```sh
blood run smokecheck.main --release
```

Measured on a shared four-core Linux x86-64 virtual machine, using one core. The second column is `--fine`, which made the pictures.

| Measure | 0.2 m cells, 5 s | 0.1 m cells, 8 s |
| --- | ---: | ---: |
| Smoke added | 30.75 g | 39.60 g |
| Mass error | below 0.000001 g | below 0.000001 g |
| Left through the door | 0.07 g | 0.44 g |
| Through a sealed wall one face thick | 0 g | not run |
| Largest leftover flow in a cell | 0.005 m/s, from 6.0 | 0.040 m/s, from 8.9 |
| Most cells solved | 44,444 | 179,876 |
| Memory | 12.2 MB | 38.5 MB |
| Step time p50 / p95 | 55 / 73 ms | 326 / 404 ms |

The paddle matters: after three seconds in the sealed room, 34% of the smoke is below 1.8 m with the paddle and 22% without it. At 0.1 m the solve reached its limit of 120 iterations, which leaves the larger flow.

## Limits

This is a CPU reference. The Metal compute version, GPU time and GPU memory are not done, and the cost above is too high for a game frame at this size. Hot gas does not expand. Cells cannot show objects thinner than about one cell unless they are walls. Moving solids thin the smoke ahead of them slightly, though the total stays exact.
