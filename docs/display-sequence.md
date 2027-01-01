# Catching one stale image between checkpoints

A hitch and a held image can happen on different frames. Use the [replay windows](replay-windows.md) to investigate what changed in a surface. Use the sequence test to find the first wrong picture anywhere along a repeated route, even when its presentation time looks normal.

## Reproduce a held frame

Export a fresh consumer and its kit from the same revision with Blood 0.0.19.

```sh
set -e
stage=$(mktemp -d)
git archive HEAD examples/consumer | tar -xf - -C "$stage"
root="$stage/examples/consumer"
git archive HEAD LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal | tar -xf - -C "$root/kit"
cd "$root"
blood run prism.film_check --release -- --pictures
cd prism-results/film
cmp control-24.png observed-25.png
cat held.json
```

The consumer renders a moving fence on the CPU. It compares 56 first-pass images, 56 warm images and 169 images over three laps and a wrap against a separate 56-picture control. It checks 706,405 samples on stable surfaces across the three passes. The launch, GPU, memory, input and presentation data here are fixtures. Only the cost of hashing the rendered bytes uses a live clock.

An injected hold repeats the previous colors while keeping the current camera, geometry, material and clock. The [saved window](evidence/held-image.json) locates frames 81–82. Frame 82 has an ordinary 16,667 µs interval. Its tick is 81 and its phase is 25. The slowest interval is a separate 64,000 µs event at frames 92–93. The p50, p95 and p99 intervals are all 16,667 µs. The stable controls and the expected rejection must both succeed.

| Control at phase 25 | Submitted colors at phase 25 |
| --- | --- |
| ![Expected fence slats](evidence/held-control.png) | ![Prior colors held for one frame](evidence/held-submission.png) |

[Watch the same lap and its absolute RGB difference](evidence/held-image.mp4). The 10 fps clip pauses on the held image for inspection. The other 55 pairs are byte-identical. The stills use nearest-neighbor enlargement. The clip has no timing role.

Run `blood run rakt.bench` at the repository root for **Temporal image sequence**. The [checker](../bench/trial_pictures.blood) reopens the raw passes and saved windows from the exported consumer and again from the benchmark archive. Its `film` directory contains the clean passes, control digests, injected window and surface report. Use `--pictures` in the consumer to regenerate the PNGs.

## Check every presented image on Metal

First run the [ordinary sustained profile](sustained.md) alone and preserve its report. On the same dedicated foreground 16 GB M5 MacBook Air, with the same power and display settings, run one of the following in a separate checkout or after saving the first archive.

```sh
blood run rakt.bench -- --sustain-images
# For a manual desktop launch instead
blood run rakt.bench -- --sustain-images-desktop
```

This diagnostic has its own **M5 foreground image sequence** and **M5 image sequence hitches** results. It uses the same exclusive lock, focus checks, power checks and six passes as the sustained profile. The first process and four warm passes each attempt 600 frames. The last attempts 18,001 and must span at least 299 seconds. The 12 independent PNG comparisons remain in force.

[Journey](../examples/consumer/prism/air_trial.blood) copies each 1280 × 720 drawable into a shared BGRA texture in its draw command before presentation. Two copy slots consume 7,372,800 bytes of pixel storage plus driver overhead. The CPU reads a slot only after its own command retires. It digests complete rows with BLAKE3 and saves the frame ID, tick, digest and read time in the same pass as the presentation stamps and crystal observations. The copies require [framebufferOnly](https://developer.apple.com/documentation/quartzcore/cametallayer/framebufferonly) to be disabled. Copying, reading, hashing and retaining this evidence affect timing and memory. Use the ordinary profile for the cost of an uninstrumented frame.

After the timed passes, a fresh renderer draws a full independent offscreen lap at the same camera and clock. The archive contains the 600 distinct references in `control.json`, raw observations and pictures in `pass-N.json`, and the first difference and worst interval in `images-N.json`. The [comparator](../engine/trial_pictures.blood) uses tick modulo 600 for lookup. A cut or skipped presentation interrupts an adjacent pair. A hold requires a changed reference and pixels equal to the preceding submitted image.

Expect 21,001 exact matches, full presentation evidence and successful pacing checks. A missing presentation is incomplete even when the copied pixels match. The verifier recomputes the digests of the archived control and raw passes, joins the image and display rows by frame and tick, and rebuilds the reports. For a failure, inspect the saved pair and the corresponding camera and crystal rows. Raw images for arbitrary frames are not retained. A deterministic rendering error shared by the control and submitted views can still pass. The drawable copy describes the game's output before the display compositor.
