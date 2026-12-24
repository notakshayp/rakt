# Runoff and surface tracks

[Simulation](../engine/runoff.blood) · [Accelerated storm](../examples/consumer/prism/rain_path.blood) · [Shared checks](../bench/runoff.blood)

## Play the route

Run `blood run rakt.bench` from a committed checkout with Blood 0.0.19 or [export Prism](entities.md) and run `blood run prism.rain_path`. Compare the slow and fast records. Each digest covers all 180 complete states and the emitted event lists in order.

The game drives four one-square-metre patches. Two are exposed, one has a roof and the last receives half of the precipitation. A higher stream feeds a pool with a 2 m² bed. The entire storm lasts 18 seconds of playback. The 30 Hz route rasterizes coarse tracks, omits the path for nine ticks and returns at full detail. It discards and restores simulation state twice. The 60 Hz reference keeps full detail and remains resident. The game times the weather steps separately from images, queries, serialization and hashing.

| Check | Expected result |
| --- | --- |
| Gross precipitation | 280,000 mL |
| Intercepted by cover | 105,000 mL |
| Evaporated | 12,800 mL |
| Released at outlet | 162,200 mL |
| Peak pool rise | 28,880 µm |
| High stream over bank, then below | Ticks 13 and 31 |
| Pool over bank, then below | Ticks 19 and 117 |
| Foot and wheel samples at tick 50 | 6 and 10 mm |
| Exposed snow and ice at tick 50 | 30 and 4.4 mm water equivalent |
| Final storage | Zero |

## Use the engine

Create a [material catalog](surfaces.md) and call `rakt.runoff.open`. Patch indices start at zero. Basin IDs start at one. A downstream link must point to an earlier basin, with zero reserved for water leaving the system. This order prevents cycles. The basin level is its bed height plus volume divided by horizontal area.

Select a fixed simulation interval. For every tick supply precipitation, the maximum phase change, evaporation in micrometres per tick and temperature in degrees Celsius. Cover is in thousandths. Below zero, snowfall accumulates and pond water can freeze. Above zero, snow melts before ice and evaporation acts on liquid. At zero precipitation is liquid and neither phase change nor evaporation occurs. Capacity overflow and drainage feed the basin. The engine traverses connected beds from highest index to lowest with bounded outflow. Emit a crossing only when the final level changes sides of a bank threshold.

Read `events` after each step and before unloading. The last delivered events are transient. `balance` records cumulative fluxes and current storage. `conserved` tests exact millilitre equality. `snapshot` and `restore` retain the topology, material revisions, water stores and latest marks and reject inconsistent budgets. The app owns durable files and the clock. Up to 4,096 patches, 256 basins and one million ticks fit the bounded state.

`mark` stores one footprint and one wheel sample per patch with position, tick and indentation limited by available snow and water. Compaction leaves mass unchanged. These samples persist until overwritten or fully dry. `response` resolves the shared material with current wetness and returns traction, impact clip, gain and absorption. Ice reduces traction and snow muffles the contact. These are contact parameters for a game mixer. The model uses uniform patches, rate limits and a flat basin bed. It does not solve three-dimensional fluid flow.
