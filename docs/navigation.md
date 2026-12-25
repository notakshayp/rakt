# Tiled navigation and crowd decisions

For bridges, stairs, different agent sizes and separate goals, use [layered navigation](routes.md).

[The public API](../engine/nav.blood) is in `rakt.nav`. The [standalone market](../examples/consumer/yard/crowd.blood) supplies its floor plan, bell, target changes, behaviour tree and queue policy. The engine has no renderer dependency.

## Build a route

1. Create `grid(width,height,tile,climb)`. Positive dimensions must be multiples of the square tile edge and the total grid cannot exceed 1,048,576 cells. Cells use zero-based row-major IDs. Use `cell` for checked lookup and `open` to test residency and obstacles.
2. Supply each tile to `patch` with tile coordinates and signed 32-bit heights in row-major order. Cardinal movement accepts absolute height differences up to `climb`. An empty patch unloads the tile. Move actors out before unloading their cells. `obstacle` toggles a blocked cell. `link` adds or removes a bidirectional traversal between two cells at unit cost. A cell supports one link. Both endpoints must be open to traverse it.
3. Call `solve(mut g,target,budget)` until complete or the tick's work allowance is exhausted. The first call after an edit or a target change initializes an O(grid area) distance array. Each call then expands at most `budget` cells, checking at most five edges per expansion. The reverse breadth-first field serves everyone headed to this target. Use separate grids or solve sequentially for distinct goals. Unloaded or obstructed targets clear the field and return None.
4. Call `distance` or `steer` for one actor. An undiscovered cell is pending until the frontier empties. Then it is unreachable. A discovered cell can move immediately. The descending tie order is positive X, positive Y, negative X, negative Y and link. An optional full-grid occupancy mask excludes reserved destinations.
5. Use `crowd` for simultaneous local reservations. Supply actors in stable slot order. Longer waits get priority with ties resolved by slot. The solver reserves all starts and accepted destinations, tries alternate descending edges, then yields. It rejects duplicate or unavailable starts. Reaching a goal is acknowledged on the next tick, after which the actor leaves occupancy. A different game can use `steer` directly to implement its own arrival rule. This discrete policy does not solve arbitrary opposing flows.

## Perception and behaviour

`sight` traces between cell centres with a Euclidean range and conservative grid corner checks. Closed and unloaded cells block sight. Height affects climbing only. `hearing` reads a game-authored event with ID, tick, cell and strength. At the scheduled tick its level falls by one unit per Manhattan step, including through walls. The event describes a sound for simulation and requires no audio device.

`decide` evaluates a pure binary behaviour tree of up to 64 nodes, root last. Child indices must precede their parent. Conditions require all specified fact bits. An action succeeds with a game-defined numeric value. A sequence continues on success and a selector tries its second child on failure. The result carries the selected action and a bit mask of nodes on the short-circuit path. The game applies the action.

The market uses hearing bit 1 and sight bit 2. Action 3 investigates an alarm, 2 pursues a visible target and 1 searches. An alarm redirects the crowd's destination to the sound cell. For an example, inspect `narrow.route.alarm[23]`. At tick 9 actor 23 hears sound 71 at level 31. Nodes 0, 1, 2 and 8 select action 3. The visited mask is 263.

## Reproduce

Run `blood run rakt.bench` from a committed revision. For the standalone game with Blood 0.0.19, run these commands from the repository root.

```sh
set -e
stage=$(mktemp -d)
git archive HEAD examples/consumer | tar -xf - -C "$stage"
root="$stage/examples/consumer"
git archive HEAD LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal | tar -xf - -C "$root/kit"
cd "$root"
blood build yard.crowd_route -o market-check
./market-check
```

The 28 × 16 market uses 4 × 4 tiles and 24 actors. The first run counts only cells X = 0–8, Y = 0–7 as on screen. The replay counts every cell. Both must produce identical decision records, event order, actor-state digests and arrival ticks.

| Tick | Game event | Expected effect |
| --- | --- | --- |
| 0–5 | Approach the open doorway | One actor crosses |
| 6–7 | Block the doorway, raise a ledge | Remaining actors need the paired crossing |
| 8–9 | Unload its landing tile, ring a bell at (24, 13) | 46 unreachable actor-ticks, 24 listeners including 13 off screen |
| 10 | Reload the landing | All 23 remaining crossings use the link |
| 15–16 | Move the target twice | The field updates and all actors reach (26, 9) |
| 22–76 | Depart on arrival | All 24 arrive without a shared destination in the same tick |

The fixture caps each solve at 64 expansions and uses at most seven slices per tick. Expect 3,045 expansions, 1,288 decisions, 457 congestion yields, a longest wait of 14 ticks and zero waits reaching the 16-tick stuck threshold. The game checks every occupied destination and hashes every tick's decisions and actor state. Each run measures elapsed nanoseconds of CPU work across 80 fixed simulation ticks, with nearest-rank p95 and maximum tick times. This includes terrain changes, perception, planning and steering. Setup, replay hashing and post-step verification are excluded.
