# Exposure and motion blur

[Exposure](../engine/exposure.blood) · [Motion blur](../engine/shutter.blood) · [Example](../examples/consumer/prism/daylight.blood) · [Check](../bench/daylight.blood)

`rakt.exposure` adapts the picture to bright and dark places, like an eye. `rakt.shutter` blurs fast motion, like film.

![A walk from a cave into sunlight, and a pan past a railing](evidence/daylight.png)

Top: exposure fixed inside the cave. Middle: the same moments with adapting exposure, 1, 9 and 17 seconds in. Bottom: a sharp frame, the fast blur and film sampled at 64 moments. The lamp is held in the hand, so it stays sharp.

## Exposure

```blood
let ev = rakt.exposure.meter(eye,width,height,color.view_of()) ?? return .None
if !rakt.exposure.adapt(eye,mut state,ev,seconds,cut) { return .None }
let gain = rakt.exposure.scale(eye,state)
```

Meter linear light before any look is applied. A picture an eighth of the size is enough. `low` and `high` limit how far it adapts, `darken` and `brighten` set the speed, and `compensation` makes the result brighter or darker on purpose. The meter ignores the darkest 40% and brightest 5% of the picture, so a sun or a black corner does not control it. Set `cut` on the first frame of a new shot.

Once settled, changes under `calm` doublings are ignored, so a flickering torch does not pump the picture.

## Motion blur

`blur` takes linear color, depth in metres and motion in pixels per frame. `angle` is the shutter angle: 180 degrees leaves it open for half the frame. Give objects fixed to the screen zero motion.

Offer players `on` and `strength`. Some people feel ill with motion blur, and off returns the frame exactly.

## Check it

The **Exposure and motion blur** row in the [shared suite](benchmarks.md) runs both scenes. In an exported SDK:

```sh
blood run daycheck.main --release
```

| Measured | Result |
| --- | ---: |
| Error against film, sharp frame | 0.050 |
| Error against film, fast blur | 0.018, 2.8 times closer |
| Change to the lamp in the hand | 0 |
| Error in the 6 pixels around the lamp, sharp / blurred | 0.073 / 0.041 |
| Exposure in the cave / in the sun | -2.7 / 4.7 EV |
| Picture lost to black or white, fixed / adapting | 99% / 0% |
| Changes of direction while adapting | 0 |
| Largest gap between 15 and 60 Hz | 0.04 EV |
| Blur on one CPU core, 320 by 180 | 42 ms |
| Metering 40 by 22 pixels | 0.02 ms |

Errors are root mean squares of displayed green, from 0 to 1, over four frames. Times are from a shared Linux x86-64 virtual machine.

## Limits

The blur is a CPU reference and too slow for play. The Metal version, its GPU time and the link to the [look graph](looks.md) are not done. Thin objects that move fast blur less evenly than on film, and nothing outside the picture can blur into it. For exact results in exported video, use [film export](film.md).

## Keep the camera clear of walls

Use [`rakt.camera.boom`](../engine/camera_boom.blood) after the physics update. Give it the shoulder pivot, the desired eye, the lens clearance radius in metres and an outward travel limit per simulation tick. The sphere sweeps the line from the pivot to the desired eye. A wall pulls the eye in immediately and leaves one millimetre of backoff. When room opens up the eye moves outward at the requested rate. The result includes the resolved eye, distance and first blocker on the desired line. Pass the returned distance on the next tick, or pass `.None` after a deliberate camera cut.

Use the physics filter and ignored body ID to pass through the player's collider. Choose a radius that covers the camera's near plane. Invalid coordinates or settings and an obstructed pivot return `.None`. Choose a different pivot or viewing mode in that case. Aim and project from the returned eye with the game's own camera. This query uses the supplied world snapshot and the physics shape rules, including one-sided meshes. Orientation, interpolation across moving pivots, and blending between camera rigs are separate.

After [exporting the SDK](physics.md#run-the-independent-lab), run:

```sh
blood run prism.shoulder_boom --release
```

The fixture moves a shoulder alongside a wall for 18,000 fixed ticks, the equivalent of five minutes at 60 Hz. A trigger and an excluded layer lie on the centre line. The baseline checks the centre ray at each shoulder pose. The ray passes, but a separate point-to-box distance check finds the lens sphere inside the wall. The swept sphere clears all the checked poses. The test repeats the route and compares the exact eye, arm length and blocker at each tick.

| Measured CPU result | Observed |
| --- | ---: |
| Clipped poses with a centre ray | 4,560 |
| Clipped poses with a swept sphere | 0 |
| Boom distance at the grazing pose with a 3 m target | 1,349 mm |
| Largest outward recovery step | 80 mm |
| Returns to full distance | 60 |
| Identical replay poses | 18,000 |

The **Shoulder camera** row in the [shared suite](benchmarks.md) reports the same checks. Route time includes preparing the test world, comparing collision against the wall and saving the pose trace. Live frame time and rig blending require separate checks.
