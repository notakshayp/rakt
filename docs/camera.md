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

Use the physics filter and ignored body ID to pass through the player's collider. Choose a radius that covers the camera's near plane. Invalid coordinates or settings and a penetrating pivot return `.None`. Choose a different pivot or viewing mode in that case. A pivot touching a surface can stay still, move along it or move away. A sweep into the surface holds the eye at the pivot and reports the blocker. Aim and project from the returned eye with the game's own camera. This query uses the supplied world snapshot and the physics shape rules, including one-sided meshes. Orientation, interpolation across moving pivots, and blending between camera rigs are separate.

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

### Start the boom in contact

The same command checks a 0.25 m lens starting tangent to a wall at a pivot 0.25 m from its face. For [#295](https://github.com/notakshayp/rakt/issues/295), copy the updated `prism/shoulder_boom.blood` into an SDK exported from [c6b264c](https://github.com/notakshayp/rakt/commit/c6b264c42c7f898f48c92f3fdd7ca419f4461ee8) and compare it with a complete export of the updated revision. Both runs use Blood 0.0.19.

| Native Linux x86-64 result | Earlier camera | Updated camera |
| --- | --- | --- |
| Overlap contact depth | 0 mm | 0 mm |
| Arm when moving away | No pose | 2,000 mm |
| Motion parallel to the wall, stationary pivot, projected lens | No pose | Valid pose |
| Sweep into the wall | No pose | 0 mm arm with blocker |
| Additional body penetrating the pivot | Refused | Refused |
| Existing route replay | 18,000 exact poses | 18,000 exact poses |
| Fixture exit | 1 | 0 |

The additional body has the higher stable ID, so ordinary overlap still reports the tangent wall first. The penetration check considers the second body and accepts the motion when the caller explicitly ignores that body. The projected lens uses the same pivot check. These are CPU fixture results.

### Clear the projected near plane

Use `rakt.camera.boom_projection` with the desired `rakt.spatial.Projection` when the viewport, focal length, near distance or lens shift can change. It sizes the swept sphere to contain the farthest near-plane corner and honours the game's minimum radius. It uses the same pivot and sweep, collision filters and bounded recovery as the fixed-radius boom. The sphere is conservative and can shorten the arm before the near plane would touch the wall. Invalid projections and obstructed pivots return `.None`.

In the [standalone export](physics.md#run-the-independent-lab), run:

```sh
blood run prism.camera_near_plane --release -- --captures
```

The same scripted shoulder move runs for 18,000 ticks with the default 250 mm boom and with projection clearance. An independent wall-box check measures the rendered near-plane corners. The two CPU captures in `prism-results/camera-near-plane/` show tick 150, one of the deepest fixed-radius intrusions.

| Fixed radius | Projection clearance |
| --- | --- |
| ![Camera with part of its near plane through the wall](evidence/camera-near-fixed-150.png) | ![Camera pulled back to keep the near plane clear](evidence/camera-near-fitted-150.png) |

| Linux CPU result, Blood 0.0.19 | Fixed radius | Projection clearance |
| --- | ---: | ---: |
| Clipped near-plane poses | 4,800 | 0 |
| Peak near-plane intrusion | 144 mm | 0 mm |
| Returns to full distance | 60 | 60 |

The fitted camera's largest outward step was 69 mm with an 80 mm limit. All 18,000 fitted poses matched their replay. The portable **Camera near-plane clearance** benchmark runs the probe without captures. Foreground Metal and live camera switching remain separate checks for [#295](https://github.com/notakshayp/rakt/issues/295).

## Blend between gameplay cameras

Sample [`rakt.camera.blend`](../engine/camera_blend.blood) from the simulation clock. Pass the fixed starting and destination cameras, the elapsed ticks and the duration. The first and final samples return the original cameras. Use `.Smooth` to ease in and out, or `.Linear` for evenly spaced samples. Yaw takes the shortest arc across the wrap. At an exact endpoint the stored yaw can return to a different turn while the heading stays continuous. Use wrapped angular differences to measure the turn between samples. Eye position, pitch, focal length and near distance interpolate. Use the last sampled pose as the start if the destination changes during a transition.

```blood
let camera = rakt.camera.blend(from,to,elapsed,duration,.Smooth) ?? return .None
let desired = rakt.physics.V {x:camera.eye.x,y:camera.eye.y,z:camera.eye.z}
let arm = rakt.camera.boom(world,pivot,desired,settings,previous_m) ?? return .None
camera.eye = rakt.spatial.v(arm.eye.x,arm.eye.y,arm.eye.z)
```

For a shoulder view use the current pivot and physics snapshot. Carry the resolved arm distance to the next tick. The blend samples the desired view, and the boom can still pull the view in immediately when a wall newly obstructs it. Use a deliberate cut for a teleport. A blend refuses a zero duration, non-finite camera input or a nonpositive focal distance or near plane. It does not choose a camera, track a target or plan a path around level geometry.

### Check five camera poses

After [exporting the SDK](physics.md#run-the-independent-lab), run:

```sh
blood run prism.camera_blend --release -- --captures
```

Both controls use the same five authored poses and change the target pose at the same ticks. The smooth route interpolates each transition over 60 fixed ticks. The paired PNGs show the separate consumer's software raster at tick 15 of the first transition, before the blend reaches its destination.

| Direct switch | Smooth blend |
| --- | --- |
| ![Direct switch already at the right-hand viewpoint](evidence/camera-cut-15.png) | ![A quarter of the way in time from the left-hand viewpoint](evidence/camera-blend-15.png) |

The command writes these images to `prism-results/camera-blends/`. In the native Linux run:

| Measurement | Direct switch | Smooth blend |
| --- | ---: | ---: |
| Largest clear-space eye step | 1,728 mm | 44 mm |
| Largest yaw step | 504 mrad | 13 mrad |
| Largest zoom step | 35 px | 0.875 px |
| Exact keys in clear space | 5 | 5 |

A separate 241-tick pass puts a wall behind the player. One pivot overlap and one sweep resolve each camera sample. The wall blocks all 241 desired views, the resolved lens clips zero times and its largest move is 30 mm. Replaying the wall pass matches all 241 poses bit for bit. The **Gameplay camera blend** row in the [shared suite](benchmarks.md) checks the same route. The images and timings are from the CPU fixture. Live player switching, rails, shake and editor controls are separate work.

## Select a gameplay camera by priority

Offer the eligible rigs on the simulation clock. Each rig has a nonzero stable ID, a signed priority and a desired pose. The director selects the highest priority and uses the lowest ID on a tie. Offer order can change each tick. The first winner is immediate. When it changes, including during an existing transition, the next blend starts from the outgoing pose at that same tick. The outgoing rig uses its current offer if still eligible, or its last valid offer if it was removed. The same winning ID can supply an updated desired pose without restarting the blend.

```blood
let director = rakt.camera.director(24,.Smooth) ?? return .None
// In the fixed-tick update, carry the director to the next tick.
let selected = rakt.camera.direct(mut director,eligible,tick) ?? return .None
```

A director accepts 1–32 poses per tick and rejects repeated IDs, invalid poses and a backwards clock. A rejected offer preserves the prior state. The scan does no physics work. For collision, pass the selected pose to the [swept shoulder boom](#keep-the-camera-clear-of-walls). Live game integration and editor preview remain open.

### Check an interrupted selection

Run the command below after [exporting the SDK](physics.md#run-the-independent-lab).

```sh
blood run prism.camera_priority --release -- --captures
```

Prism offers five rigs over 96 fixed ticks. From ticks 12 through 27 it reverses the order of two equal-priority rigs each tick. At tick 28 it changes the winner during the previous 24-tick blend. The direct-cut control takes the first rig on a tie. The director switches only on the four intended changes and continues from the outgoing sampled pose. These paired software captures show the same scene at the interruption tick.

| Direct priority cut | Managed handoff |
| --- | --- |
| ![Direct cut at the new camera](evidence/camera-priority-cut-28.png) | ![Managed handoff at the outgoing pose](evidence/camera-priority-director-28.png) |

The native Linux run measured a largest eye step of 1,728 mm with direct cuts and 99 mm with the director. The 15 tie flips fell to zero. All 96 selected IDs and poses matched bit for bit on replay. The command writes both PNGs to `prism-results/camera-priority/`. The **Gameplay camera priority** row runs the same CPU fixture without capture.

### Hand off from a moving rig

The same `prism.camera_priority` command also starts a linear blend toward a rail camera that moves 250 mm per tick. A third rig takes priority halfway through the blend at tick 6. The fixture compares that handoff with a control that keeps the outgoing rig selected through tick 6.

| Eye position along the rail | Prior engine | Current engine |
| --- | ---: | ---: |
| Outgoing pose at tick 6 | 1,500 mm | 1,500 mm |
| First pose after the switch | 1,375 mm | 1,500 mm |
| Destination at tick 14 | −1,000 mm | −1,000 mm |

To reproduce the first column, copy only `examples/consumer/prism/camera_priority.blood` from this revision into an SDK export of its parent and run `blood run prism.camera_priority --release`. The old run reports `ok: false` because it uses the outgoing rig's previous offer. The current run reports `ok: true`. These are deterministic CPU poses. This check does not measure live switching or wall clearance.

## Frame a moving group

Give [`rakt.camera.frame_group`](../engine/camera_group.blood) the authored projection and 1–32 world-space spheres covering the actors. The camera moves backward only as far as needed to fit every sphere within the inset at each edge. It keeps the authored orientation and focal length. The inset is a fraction of the full viewport on each side, below one half. Supply the maximum pullback in metres.

```blood
let lens = rakt.spatial.projection(camera,320,180)
let group = rakt.camera.frame_group(lens,targets,0.1,6.0) ?? return .None
lens.camera = group.camera
```

The fit checks four side planes, near clearance and any supplied far plane. The edges of a shifted lens can limit how far the camera pulls back. The fit rejects malformed targets or a group that cannot fit within the valid distance range. It checks the actual eye after world-coordinate rounding. If a rounded eye fails the fit, the solver tries up to three further retreats within the solved bounds, based on the next representable coordinate along each axis. Every candidate has to pass all lens planes and the movement budget. The solver returns the smallest passing candidate it tried, and `pullback_m` reports the distance the eye actually moved. The solve uses no physics queries. Treat the result as the desired view and use the [shoulder boom](#keep-the-camera-clear-of-walls) when walls constrain the camera. Combined group framing and wall clearance still require a route check for [#295](https://github.com/notakshayp/rakt/issues/295).

From the [standalone Prism workspace](metal-consumer.md), render the same 120-tick spread and reunion with the fixed lead camera and with group framing.

```sh
blood run prism.camera_group --release -- --captures
```

The two matched tick-60 PNGs come from the native CPU renderer. The orange block represents the second actor. The command writes the images to `prism-results/camera-group/`. The **Group camera framing** row runs the same fixture without saving the PNGs.

| Fixed lead camera | Group framing |
| --- | --- |
| ![Lead actor visible at the widest part of the route](evidence/camera-group-fixed-60.png) | ![Both separated actors inside the camera at the same tick](evidence/camera-group-fit-60.png) |

| Native Linux x86-64 with Blood 0.0.19 | Fixed | Group |
| --- | ---: | ---: |
| Ticks that lose an actor | 35 | 0 |
| Ticks with both actors inside the 10% inset | 45 | 120 |
| Second-actor pixels at the widest spread | 0 | 440 |
| Maximum pullback in metres | 0 | 4.934 |

The group camera returned to the authored eye as the actors reunited. The second run reproduced all 120 poses and actor ID counts. The reported route time covers CPU drawing and ID checks. Foreground Metal timing, player-controlled changes and a route with walls remain pending.


### Check large world origins

Run `blood run prism.camera_group --release | jq '.origins'` in the exported SDK. Each row uses a half-metre sphere at the authored eye, a 180 × 180 projection with focal length 90 px, and zero yaw and pitch. To repeat the baseline, copy only the revised `prism/camera_group.blood` into an SDK exported from [921cc11](https://github.com/notakshayp/rakt/commit/921cc11fedbc4f9615f94b37935153284a2ead04).

| Eye Z in metres | Near plane / budget in metres | Baseline | Revised |
| ---: | ---: | --- | --- |
| 0 | 0.5 / 1 | Moves 1 m, nearest depth 0.5 m | Moves 1 m, nearest depth 0.5 m |
| 16,777,216 | 0.5 / 1 | Moves 1 m, nearest depth 0.5 m | Moves 1 m, nearest depth 0.5 m |
| 10¹⁶ | 0.5 / 1 | Reports 1 m, moves 0 m, nearest depth −0.5 m | No fit |
| 10¹⁶ | 1 / 1.5 | Reports 1.5 m, moves 2 m | No fit |
| 10¹⁶ | 1 / 2 | Reports 1.5 m, moves 2 m | Reports and moves 2 m, nearest depth 1.5 m |

The baseline route exits 1 with the added checks. The revised route exits 0. The original 120-tick route counts and both PNGs match the earlier export. The focused native tests also reject a rounded pose that crosses a far plane or shifted side plane. [Issue #295](https://github.com/notakshayp/rakt/issues/295)

### Keep a side-plane fit after translating the shot

Run `blood run prism.camera_group --release | jq '.translations'` with Blood 0.0.19 in the standalone SDK. In a 180 × 180 projection with 90 px focal length and a one-eighth inset, put two 0.6 m spheres at X ±1.575 m, 2 m ahead of the eye. Translate the camera and actors along Z together. The budget is 2 m. For the control, copy only the updated `prism/camera_group.blood` into an SDK exported from [c3c2055](https://github.com/notakshayp/rakt/commit/c3c2055b636bc15ef7b6b155406b126bebab660e).

| Eye Z in metres | Control pullback | Revised pullback |
| ---: | ---: | ---: |
| 0 | 1.1 m | 1.1 m |
| 4,096 | No fit | 1.1000000000003638 m |
| 16,777,216 | No fit | 1.1000000014901161 m |

Both translated poses still refuse a 1.1 m budget or a 3.7 m far plane because the next representable retreat would cross the bound. The control fixture exits 1 and the revised fixture exits 0. All 120 earlier CPU replay poses match, and both tick-60 PNGs still match the committed captures byte for byte. [Issue #295](https://github.com/notakshayp/rakt/issues/295)

### Check the translation report

From the repository root with Blood 0.0.19, run the same report validation used by the shared **Group camera framing** benchmark.

```sh
blood test --engine native --release --show-output -k 'group camera benchmark rejects stale translation evidence'
```

The complete report passes. Reports with an absent or empty translation list, three zero origins, a missing refusal flag, or a pullback outside the tolerance must fail. Each control retains the successful route and rounded-eye measurements. The shared benchmark at [3641c98](https://github.com/notakshayp/rakt/commit/3641c9836e4a3e13983a0cc65558d481250fb9d4) accepted these controls because it never inspected the translations. In an exported SDK, `blood test --engine native --release -k 'group camera demo requires all translated poses and refusal controls'` checks the same guards on the demo's typed measurements.

### Frame the group at a wall

For [#295](https://github.com/notakshayp/rakt/issues/295), use `rakt.camera.widen_group` when a [projection boom](#clear-the-projected-near-plane) moves the camera closer than the desired group view. Sweep with clearance for the lowest permitted focal length, then give the resulting eye, the original lens settings and the same targets to the width check. For an eye that already frames the group, the authored focal length is returned unchanged. Otherwise the solver widens up to the explicit bound. It keeps the eye, orientation, near plane and projection shift. It returns no view if the whole group still cannot fit or violates the near or far plane. The game decides what to do when both characters cannot fit.

After [exporting the SDK](physics.md#run-the-independent-lab), run from the consumer package:

```sh
blood run prism.camera_wall_group --release -- --captures
```

The 120-tick CPU route compares the original group fit followed by projection-boom collision with the same boom and the bounded width correction. The rear wall obstructs the desired camera on 75 ticks. Both passes have an 80 mm maximum outward step and the same eye and wall clearance at the widest spread. The command writes the two tick-60 captures to `prism-results/camera-wall-group/`.

| Fixed focal length | Wall-constrained width correction |
| --- | --- |
| ![The teal lead actor at the left of the narrow frame and the partner out of view](evidence/camera-wall-group-fixed-60.png) | ![Both actors visible from the same eye in the widened frame](evidence/camera-wall-group-widened-60.png) |

| Blood 0.0.19 native Linux x86-64, CPU scene | Fixed focal length | Width correction |
| --- | ---: | ---: |
| Ticks with both target spheres and visible actor IDs inside the 10% inset | 32 | 120 |
| Ticks without any partner ID pixels | 15 | 0 |
| Partner ID pixels at tick 60 | 0 | 498 |
| Eye Z at tick 60 | −4,899 mm | −4,899 mm |
| Focal length at tick 60 | 170 px | 87.095 px |
| Wall contacts against the lens clearance sphere | 0 | 0 |

The corrected route restored the authored eye and focal length when the actors reunited. A second pass matched all 120 poses and actor ID counts. The **Group camera at a wall** benchmark checks the same scene. Framing checks the bounds against the lens. Occlusion between the camera and a target, arbitrary wall layouts, foreground input and Metal timing require separate checks.

## Check group sight lines before selecting a view

For [#295](https://github.com/notakshayp/rakt/issues/295), call [`rakt.camera.group_centers_visible`](../engine/camera_group.blood) for each candidate lens after resolving the eye against walls. It checks the existing group inset and traces a segment from the eye to each actor's center. Use a physics filter for the world's blockers. Put the actor colliders on a layer outside that filter. A view with invalid inputs, an out-of-frame group or a blocked center returns `false`. The call makes at most one ray per target and accepts up to 32 targets. A game can try another authored view or keep a fallback when all candidates are refused.

In the [standalone Prism export](metal-consumer.md#check-assets-before-opening-metal), run with Blood 0.0.19:

```sh
blood run prism.camera_occlusion --release -- --captures
```

The same partner crosses behind a concrete pillar and returns in both passes. The original pass selects the preferred view by `frame_group`. The second pass checks sight lines and can step to the alternate view. Both images are actual 320 × 180 CPU output at tick 60. The orange block is the second actor.

| Frustum selection | Sight-line selection |
| --- | --- |
| ![Pillar hides the orange actor](evidence/camera-occlusion-frustum-60.png) | ![Both actors are visible from the alternate view](evidence/camera-occlusion-clear-60.png) |

| Native Linux x86-64 result | Frustum | Sight lines |
| --- | ---: | ---: |
| Ticks with zero partner pixels | 37 | 0 |
| Partner pixels at tick 60 | 0 | 564 |
| Ticks using the alternate | 0 | 63 |

All 120 selected eyes and both actor pixel counts matched their replay. The view returned to the preferred camera. The separate SDK test puts both sight lines behind a wide wall and confirms the selection reports no eligible view. The **Group camera target occlusion** benchmark runs the same fixture without writing captures. The reported time covers CPU drawing, checking both candidates and counting actor pixels. This route uses at most four rays per tick across both views.

### Check partial cover

For [#295](https://github.com/notakshayp/rakt/issues/295), use `rakt.camera.group_samples_visible` to set the minimum number of clear sample rays for each target in a candidate view. It checks the same group inset and uses the same collision filter as the center-ray check. It samples the center and four half-radius offsets along the lens side and up axes. Request one to five clear rays per target. The function returns as soon as it can decide and uses at most five rays per target, or 160 rays for the maximum group size of 32. Small blockers can fall between samples. Use this as a bound-based visibility check.

From the [exported SDK](physics.md#run-the-independent-lab), run this check with Blood 0.0.19.

```sh
blood run prism.camera_cover --release -- --captures
```

The fixture puts a low wall in front of the partner at tick 60 of the group-camera route. Its center is visible from the primary camera. The command writes both 320 × 180 captures to `prism-results/camera-occlusion/` and reports the eye and partner object-ID counts for each sample mode. Each denominator counts the partner from the same eye with the wall removed.

| Center ray at X = 0 m | Five samples at X = −2.2 m |
| --- | --- |
| ![The lower part of the orange actor is hidden by the wall from the primary eye](evidence/camera-cover-centers-60.png) | ![The entire orange actor is visible from the alternate eye](evidence/camera-cover-samples-60.png) |
| 258 of 438 pixels visible (58.9%) | 564 of 564 pixels visible (100%) |

The pair was rendered by the native Blood 0.0.19 CPU raster on Linux x86-64, after a focused native test verified the selected eyes. The expected combined command result is `"ok":true` and exit 0. The **Group camera partial cover** benchmark runs that check without writing captures. The fixture measures one pose. Continuous visibility during transitions, route replay for partial cover and foreground Metal timing remain open.
