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

## Share the picture systems

Bounced light, fog, contact shadows, reflections and upscaling each have a second form that uses every core. Add `_shared` to the name of the call and provide `std.tasks.PoolTasks`:

```blood
let work = rakt.bounce.update_shared(mut probes,world,sky,lamps,256)
```

The light is the same to the bit on any number of workers, because both forms run the same code on the same pieces. The contact and reflection calls write into a list that you keep, so a warm frame needs no new room for pictures. Do not call them inside a crew job. Give them their own turn in the frame.

p95 in ms for the frames of the example, on a shared four-core Linux x86-64 virtual machine in a release build:

| System | Before | 1 worker | 2 workers | 4 workers |
| --- | ---: | ---: | ---: | ---: |
| Bounced light, 256 probes | 54.7 | 39.7 | 20.9 | 11.8 |
| Fog, 110,592 boxes | 53.4 | 41.9 | 23.4 | 12.1 |
| Contact shadows with smoothing, 160 × 90 | 49.8 | 24.9 | 14.3 | 7.0 |
| Reflections with smoothing, 160 × 90 | 5.1 | 6.0 | 3.1 | 1.8 |
| Upscaling to 320 × 180 | 23.8 | 12.6 | 7.5 | 4.1 |

Before is the same example at `9f18898`, on one core. Reflections gained nothing on one core. Where the rest of the one-core gain comes from:

- Bounced light looks up the direction of a surface once per sample, checks both children of each ray tree node in parallel and adds four rays at a time.
- Contact shadows work out the rays of the view once and use fewer sines and cosines.
- Upscaling converts each color once instead of nine times and reuses the weights of rows and columns.

Together these take over 35 ms a frame on four cores. A game at 30 Hz cannot spend that. Use smaller grids, or the graphics card.

## Check it

The **Frame crew** row in the [shared suite](benchmarks.md) requests 1, 2, 4 and 8 workers and runs 90 frames of each schedule. The table above used 180. It requires identical hashes of the simulation and of every image at each width and in both schedules. Blood limits the pool to the processors it finds, so eight requested workers ran as four on this machine. In an exported SDK:

```sh
blood build crewcheck.main --release -o crew-check
BLOOD_THREADS=1 ./crew-check
BLOOD_THREADS=4 ./crew-check
```

The **Picture systems on every core** row compares both forms after every frame at 1, 2, 4 and 8 requested workers. Run the same program from an exported SDK.

```sh
blood build briskcheck.main --release --lto full -o brisk-check
for n in 1 2 4 8
do
    BLOOD_THREADS=$n ./brisk-check
done
```

The report gives the actual width. Compare `state` per system across the four runs. Each pair checks 40 probe frames and 28 frames each of fog, contact shadows, reflections and upscaling, including warmup. The 516,824,064 bytes cover stored probe values and surface samples, all fog boxes and ray sums, contact and reflection colours with depth and age, and displayed and retained upscaler values. A non-finite value or a single changed bit fails the comparison.

Each row times 24 frames after warmup. `saved_p50_ns` and `saved_p95_ns` subtract shared time from serial time at the corresponding rank. A negative answer records a slowdown. The timed regions exclude preparing input scenes, comparing results and hashing. The contact and reflection passes reuse their lists on both schedules. The serial schedule uses deterministic tasks. The other three systems use their ordinary serial calls.

`alone_allocations` and `shared_allocations` count heap allocations on the caller. `worker_allocations` counts changes to the thread-local counter around each piece of shared picture work. All three must be zero after warmup. They can overlap if a worker runs on the caller, so do not add them. They cover the Blood heap inside the passes, excluding native thread startup. The [hot paths comparison](hot-paths.md#catch-a-regression) also checks all four requested systems over 240 warmed frames at smaller sizes.

### Reuse the contact buffers

`rakt.nearby.openness_measured` takes the same shot, radius, cuts, steps and frame as `openness_shared`, followed by two mutable lists of doubles. The first stores one plane height per pixel, so every ray crossing the pixel can reuse the projection. The second holds the result. Keep both lists across frames. The extra list uses 112.5 KiB for 160 × 90 pixels. `smooth_measured`, `settle_measured` and `reflect_measured` accept the same arguments as their shared forms. Each returns the worker allocation count or `None` on refusal. [Prism](../examples/consumer/prism/brisk.blood) uses all four.

The fog pass borrows the first part of the ray sum buffer to hold light just in front of each wall. It only reuses unfiltered light. Every box still reads its own history. Four SIMD lanes carry red, green, blue and density in the original corner order. Contact filters use the fourth lane for the weight or sample count. A pixel with no current surface direction discards its history when it has no neighbours to use.

### Repeat the comparison with the original serial renderer

Use Blood 0.0.19 and a clone with commit `9f18898` available. The [serial driver](../examples/consumer/prism/picture_reference.blood) uses only the original public calls. Export the original fixture and engine together, then copy in that one driver from the revision being reviewed.

```sh
stage=$(mktemp -d)
git archive 9f18898 examples/consumer | tar -xf - -C "$stage"
sdk="$stage/examples/consumer"
git archive 9f18898 LICENSE engine platform/cocoa.blood platform/window.blood platform/device.blood platform/scene.blood platform/scene.metal | tar -xf - -C "$sdk/kit"
cp examples/consumer/prism/picture_reference.blood "$sdk/prism/"
(cd "$sdk" && blood build prism.picture_reference --release --lto full -o serial)
BLOOD_THREADS=1 "$sdk/serial"
```

Run that executable and `BLOOD_THREADS=4 ./brisk-check` from the new SDK on one otherwise idle host. Alternate which goes first. Divide the median original p95 by the median four-worker p95 for each system. The target is at least 4× per system. These timing comparisons span the changes since `9f18898`. The bit comparisons use the current serial and shared algorithms. Reflections are an extra control.

Contact solving inside one physics world still runs on one worker. Metal command encoding is not split yet, and nothing here has been timed on Apple hardware.
