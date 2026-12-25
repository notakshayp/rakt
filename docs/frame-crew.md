# Frame crew

[Planner](../engine/crew.blood) · [Example frame](../examples/consumer/prism/crew.blood) · [Entry point](../examples/consumer/crewcheck/main.blood) · [Check](../bench/crew.blood)

Split a frame into jobs, say what each job reads and writes, and run the jobs that do not conflict at the same time. The result is the same on every number of workers.

![Four views of 150 crates and 256 animated couriers, drawn by four jobs](evidence/crew-views.png)

Each of the four views is its own job. The images come from the CPU inspection renderer.

## Plan a frame

1. Give every shared resource a number. List one `Job` per piece of work with the numbers it `reads` and `writes`, its `priority` and the most `scratch` bytes its lane may keep.
2. Call `plan(jobs,scratch_limit)`. A job waits for each earlier job it conflicts with. Two jobs conflict when either writes something the other touches. The planner refuses more than 256 jobs, more than 64 resources in a job, or a total over the scratch limit. The limit checks what the jobs declare. It does not measure them.
3. Call `lanes(plan,states)` with one state per job. A lane belongs to a job and not to a worker, so nothing depends on which worker runs it. Split large work into a fixed number of jobs. Never split it by the number of workers.
4. Run the stages from your own `main`, which provides `std.tasks.PoolTasks`.

```blood
for k in 0..plan.stages.len() {
    let stage = rakt.crew.begin(plan,k) ?? return .None
    std.tasks.par_for_chunks_mut(mut list.slice_mut(stage.first,stage.end),1) { i, lane =>
        rakt.crew.enter(mut lane[0])
        work(snapshot,lane[0].job,mut lane[0].state)
        rakt.crew.leave(mut lane[0])
    }
    rakt.crew.finish(stage,list.view_of(),mut load)
}
```

5. Publish results on the calling thread, in job order. Use `lane_of(plan,job)` to find a job's lane. The compiler stops workers from writing shared data. It cannot tell that a job reads something you did not declare.

## Overlap simulation and rendering

Render jobs can read an immutable snapshot of the last tick while simulation jobs write the next one. Then nothing conflicts and the frame has one stage. Without the overlap, views wait for the tick they draw.

The example runs both schedules for 180 frames: two physics ticks for 150 crates, 256 couriers in eight jobs, a sound block, particles and four views. Each value is the median of three runs on a shared four-core Linux x86-64 virtual machine in a release build. Times are milliseconds.

| Workers | Schedule | Frame p50 | Frame p95 | Worst | Idle worker time | Input to image |
| ---: | --- | ---: | ---: | ---: | ---: | ---: |
| 1 | Simulate, then draw | 29.85 | 38.60 | 40.73 | 0.01 | 29.85 |
| 1 | Overlap | 29.38 | 31.67 | 37.96 | 0.00 | 63.45 |
| 2 | Simulate, then draw | 16.57 | 22.19 | 23.08 | 2.40 | 16.57 |
| 2 | Overlap | 15.97 | 17.85 | 21.12 | 1.49 | 36.53 |
| 4 | Simulate, then draw | 10.72 | 13.01 | 14.30 | 10.82 | 10.72 |
| 4 | Overlap | 9.36 | 10.55 | 13.83 | 4.78 | 23.59 |

Four workers finish a frame 2.8 times faster than one, or 3.1 times with overlap. **Overlap is not free.** On four workers it saves 1.4 ms a frame and shows input about 13 ms later. Start without it. Use it when simulation takes a large share of the frame and the added delay is acceptable.

Input to image runs from the start of the frame that samples input until the image containing it is complete. Overlapped values include the benchmark's hashing between frames. Neither includes display time.

## Check it

The **Frame crew** row in the [shared suite](benchmarks.md) requests 1, 2, 4 and 8 workers and runs 90 frames of each schedule. The table above used 180. It requires identical hashes of the simulation and of every image at each width and in both schedules. Blood limits the pool to the processors it finds, so eight requested workers ran as four on this machine. In an exported SDK:

```sh
blood build crewcheck.main --release -o crew-check
BLOOD_THREADS=1 ./crew-check
BLOOD_THREADS=4 ./crew-check
```

Contact solving inside one physics world still runs on one worker. Metal command encoding is not split yet, and nothing here has been timed on Apple hardware.
