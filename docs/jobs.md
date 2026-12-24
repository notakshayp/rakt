# Bounded preparation jobs

Use [rakt.jobs](../engine/jobs.blood) to prepare immutable staging data off the simulation thread. The [standalone Yard route](../examples/consumer/yard/main.blood) builds terrain tiles in native Blood workers. The application owns the tile formula, tick schedule and destination buffers.

## Reproduce the route

Run `blood run rakt.bench` for the shared check. For an isolated game, run these commands from the repository root with Blood 0.0.19.

```sh
set -e
stage=$(mktemp -d)
git archive HEAD examples/consumer | tar -xf - -C "$stage"
root="$stage/examples/consumer"
git archive HEAD LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal | tar -xf - -C "$root/kit"
cd "$root"
blood build yard.main -o tile-check
BLOOD_THREADS=4 ./tile-check
```

Use a native host with at least two runnable tokens and four carrier slots. The program reports the actual limits and returns 2 when the pool is too small. The [0.0.19 scheduler](https://github.com/anomalyco/blood/blob/v0.0.19/std/tasks.blood) releases a token while the caller or a worker waits. The three workers and the caller still need separate carrier slots. Run again with `BLOOD_THREADS=2 ./tile-check` to exercise the same work at a lower CPU ceiling. Both runs compare one worker with three workers on identical game inputs. The benchmark checks both runs against the same expected state sequence.

| Tick | Expected result |
| --- | --- |
| 12 | A worker starts ticket 1 and waits at a gate. Retire its scene while the job is still running, then allow it to finish. Its result and waiting ticket 2 cannot update the new scene. |
| 24 | Reject oversized and excess jobs. Tile 3 is delayed, 4 waits for 3, 5 fails and blocks 6, 7 is cancelled, and 8 targets a retired buffer. Tile 9 waits for both 3 and 4. Apply 3, 4, 9 and 10 in that order. |

The replay values are `[0,511644,16374909,508129990,15752537237]`. Each value after the initial zero multiplies the previous state by 31 and adds the pixel sum of the next published tile. The worker count changes dispatch concurrency without changing this sequence.

## Owner loop

1. Create `queue(capacity,lanes,budget,buffers)` on the simulation thread. Choose 1–64 ticket slots, 1–capacity active jobs, a byte budget and 1–65,536 destination slots. Create one `ports(q)` pair for that queue. Both channels are bounded to the lane count. Do not mix ports between queues.
2. Under `std.tasks.PoolTasks`, fork a fixed number of worker loops in a `scope`. Each calls `receive`, fills the fixed-size payload, and calls `finish` exactly once, including on failure. Check `cancelled` inside long loops. Keep the simulation and destination buffers on the owner thread.
3. Fetch an `owner(q,slot)` and pass it with a game key, output byte count and priority to `enqueue`. List earlier ticket IDs from this batch as dependencies. The queue reserves the full payload before accepting each ticket. Earlier-only dependencies exclude cycles. Each work item receives the XOR of completed predecessor values as `input`.
4. Call `dispatch` until it returns None. The first call seals admission. Each successful call dispatches the highest-priority ready job, breaking ties by ticket. Poll `collect(mut q,p,false)` while simulating. At the chosen boundary use `collect(mut q,p,true)` to wait for one result if needed. Repeat dispatch and collection until the batch settles.
5. Call `cancel`, `retire_scene` or `retire_buffer` on the owner thread. Stale owners cannot enqueue. Revocation also invalidates downstream jobs. A worker can finish late but its only output is staging memory. The owner drops revoked output before publication.
6. `boundary(mut q,tick)` accepts one strictly increasing positive tick per completed batch. Earlier attempts expose no partial results. Read `result` and borrow `payload` in ticket order. The simulation decides how to apply them. `release` frees the remaining payloads and opens a new batch. Call `stop` before joining workers, then `close` the ports after the scope.

## Diagnostics

Inspect `state(q,ticket)` for one job or `stats(q)` for cumulative totals. The **Bounded tile preparation** report has `single` and `parallel` entries. Both reserve at most 32,768 bytes. Each dispatches seven 4,096-byte payloads, including the late and failed jobs. Each releases all 28,672 bytes.

- `live_bytes` includes in-flight work, queued replies and successful data held until publication and release. `peak_bytes` is its high-water mark. Counts measure logical staging bytes. Worker-local scratch space, allocator overhead, scheduler metadata and copies in the game are separate.
- `full` and `over_budget` count refused admissions. `saturated` and `dependency_stalls` count dispatch attempts blocked by lane capacity and prerequisites. `peak_in_flight` counts uncollected jobs.
- `wait_ns` sums owner waits for replies after an empty poll. `max_wait_ns` measures the longest one. `gate_ns` records the separate test handshake. Startup, shutdown, dispatch and game work are excluded. `off_thread` counts responses produced on a different thread from the collector.
- Cancellation is cooperative. A worker that ignores cancellation still holds its reservation until it returns. The simulation must time out or shut down malfunctioning external work itself.
