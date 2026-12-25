# Layered navigation

[Floors](../engine/routes.blood) · [Paths and crowds](../engine/route_paths.blood) · [Example](../examples/consumer/prism/crossing.blood) · [Check](../bench/crossing.blood)

`rakt.routes` finds ways through real 3D levels. It reads collision triangles, so floors can lie above each other, slope and end at ledges. Use [rakt.nav](navigation.md) for flat grids where everyone shares one goal.

![200 people of three sizes at 7 and 22 seconds](evidence/crossing.png)

Half of these people cross a sunken road by a bridge or a door in its wall. The other half walk along the road below the bridge. The door closes at 8 seconds. This is a CPU inspection view.

## Use it

1. `create` a map with the cell size, tile count, step height, steepest floor and up to eight `Kind`s, each with a radius and height.
2. Pass triangles to `ground`, `stream` in the tiles you need, then call `build` with the number of tiles to rebuild now. It returns how many still wait, so spread the work over frames.
3. Call `block` when a door closes and `clear` when it opens. Only nearby tiles rebuild. Add ladders, jumps and drops with `connect`.
4. Give each triangle an `area` and each area a cost per metre. Zero closes it. Where areas share a height, the higher number wins.
5. Call `find` for one path, or give `Agent`s a goal and call `update` every tick. It plans, smooths corners, avoids other agents and replans when the way changes.

```blood
let waiting = rakt.routes.build(mut map,1)
let work = rakt.routes.update(mut map,mut people,1.0/30.0,8000) ?? return .None
```

`find` answers `Found`, `Blocked` when no way exists, `Closed` when an end is not on a floor, or `Busy` past its visit limit. An agent with no way has `lost` set and tries again each second. Set `lane` to keep people to the right of corners, so opposing crowds use different sides.

## Check it

The **Layered navigation** row in the [shared suite](benchmarks.md) runs 200 people with radii of 0.3, 0.45 and 0.7 m. In an exported SDK:

```sh
blood run routecheck.main --release
```

| Measured | Result |
| --- | ---: |
| Arrived | 200 of 200 |
| Went over / under the bridge | 100 / 100 |
| Planned again after the door closed | 35 |
| Wall contact | none, closest gap 0.008 m |
| Longest time without moving | 0.5 s |
| Last arrival | 85.6 s |
| Building all 24 tiles | 16.5 ms |
| Rebuilding for the door | 2 tiles, one a tick, at most 0.86 ms each |
| One tick, p50 / p95 / worst | 0.58 / 4.2 / 14.5 ms |

Times are from one core of a shared Linux x86-64 virtual machine.

In the crush on the bridge, pairs overlapped by more than 5 cm for 184 pair-ticks, about 6 seconds in total. The deepest overlap was 0.35 m. Tests also cover ceilings too low for tall agents, stairs, steep ground, area costs, one-way links, streaming and exact repeats.

## Limits

- The visit limit in `update` stops new searches but does not split one search. A long search causes the worst tick.
- Links make searches visit more cells, because walking distance no longer guides them.
- Agents stop taking part once they arrive.
- Cells use the highest point of the ground inside them, so agents step slightly on slopes.
