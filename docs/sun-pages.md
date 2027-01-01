# Paged sunlight

[Page selection](../engine/sun_pages.blood) · [Updates](../engine/sun_refresh.blood) · [Sampling](../engine/sun_sample.blood) · [Device kernels](../engine/sun_kernels.blood) · [Standalone scene](../examples/consumer/suncheck/ridge.blood)

![The shadow theatre and its page map](evidence/sun-pages.gif)

The paper screen is 25 cm from the eye. The clouds behind it are
1,024 m away. A 256-pixel focal length gives one texel per pixel on
both receivers, a difference of 4,096 times in world scale. The theatre
uses masked leaves, a wind-blown branch and grass, a dancer skinned
to two joints and a ridge 640 m away. The sun shines along +Z.
The colours and the sun disc belong to the game. The shadow test
controls which parts are dark.

The film slows the 24 updates to four per second. On the right,
amber marks a coarser substitute. Dark lines divide 64 × 64 pages.
Red increases with the number of triangles submitted for the page,
green fades with age and blue identifies its physical slot. Use
`inspect` for the exact coordinates, age, last cost and requested
and actual levels.

![Settled result on the last update](evidence/sun-pages.png)

## Try the separate game

Use Blood 0.0.19 at the repository root.

```sh
set -e
stage=$(mktemp -d)
git archive HEAD examples/consumer | tar -xf - -C "$stage"
consumer="$stage/examples/consumer"
git archive HEAD LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal | tar -xf - -C "$consumer/kit"
cd "$consumer"
blood run suncheck.main --release -- --pictures
cmp prism-results/sun/rays.png prism-results/sun/cached.png
```

The game also saves `pages.png` and, with `--pictures`, each paired
`view-0.png` through `view-23.png`. Run without the flag for timing.
Use the [Linux Vulkan requirements](linux-vulkan.md#what-you-need)
for `blood run sunvk.main --release`. On Apple Silicon run
`blood run sunmetal.main --release`. Both submit two kernels on
a changing frame and only the lighting kernel on a still frame.
Both read the device result after completion for the test.

The [shared benchmark](../bench/sun_pages.blood) runs next to
**Point shadow faces**. Use `blood run rakt.bench` from the root
or add `-- --metal` on an Apple Silicon desktop. Missing hardware
has separate skipped rows. A Metal run must report a nonzero peak
of `currentAllocatedSize` in addition to the buffer sizes.

## Use the engine

1. Size `Limits` before loading. `reservation(l,false)` counts the
   atlas, twelve bounded vectors and 4 KiB for allocation headers.
   `create` refuses a smaller budget. In device mode use `true` and
   allocate a separate persistent `page_bytes` depth buffer. Keep
   the same atlas and depth buffer paired across frames.
2. Choose the origin and light direction in `Sun`. The default texel
   is 1/1,024 m. The square covers 4,096 m at this setting, with
   4,194,304 texels per side at the finest level. Changing the origin,
   light direction or scale invalidates all slots. Put the centre
   near the action to preserve precision.
3. Provide the visible receivers from the camera, with world position,
   distance, footprint and depth bias in metres. Give `update` the
   complete caster list after animation in strictly increasing nonzero
   ID order. Give a card two triangles with the second turned. Row zero
   of the 8 × 8 mask is the low byte. A set bit casts a shadow.
4. The frame reserves a single page covering the whole projection,
   then neighbourhoods eight times coarser than requested, then
   exact pages. Within a tier, nearest demand wins, with page key
   breaking ties. The winners are protected before reclaiming the
   least recently seen slots. Keep the frame limit between one and
   `Limits.redraws`. A missing page uses the current neighbourhood
   or the whole projection. If requests exceed physical slots the
   lower-priority parts of the picture may stay coarse.
5. Only removed, added or changed footprints invalidate previous
   geometry, including off-screen slots. Bounds must include a texel
   centre on each axis. This is conservative for an occluded triangle.
   Near the eye, mark up to sixteen triangles for the additional test
   within 4 cm of the receiver. It handles gaps above 0.1 mm inside the
   usual bias. This check stops beyond 5 m.
6. On CPU use `sample`. For a device, submit `jobs`, `triangles` and
   `indices` to `sun_page_depth`, one invocation per changed texel.
   Make writes visible before `sun_page_light`. Use `receivers` with
   a preallocated list of six floats per pixel, the same triangles
   and `contacts`. The result codes are 0 for a page shadow, 1 for
   light and 2 for contact. Consume each successful batch before the
   next update. Recreate the atlas if submission fails or depth is lost.

The hard limits are 256 slots, 64 redraws, 16,384 triangles, 16,384
distinct requests including substitutes and 8,388,608 receivers.
The unit must lie between 1/8,192 and 1 m. Reject nonfinite data,
out-of-projection receivers, relative depths beyond 1,000 km and
casters outside ±16,777,216 projected texels. Bias is between 0 and 1 m.
Degenerate projected faces contribute nothing. A rejected update keeps
the previous successful frame and packets. Only the engine's generated
packets should go to the kernels. Page arrays use single precision.
The CPU and device compare hard shadows, with no ray-traced softness.

## Results and limits

The game reserves 32 pages and four redraws per frame. Filling all
29 requested pages takes eight updates. The first motion invalidates
seven pages, the dancer changes five and the grass changes seven.
Ten frames issue no depth jobs. The entire route writes 48 pages
instead of 696 for a complete rebuild every frame. There are 351,232
uses of a substitute across the route.

The independent double-precision rays and a freshly rebuilt CPU map
agree with the settled frames at all 344,064 sample points. The last
picture has 24,057 shadow pixels on the cloud bank and 9,591 on the
paper, including 176 contacts. Changing either the redraw history or
these counts fails the check.

| Linux x86-64 release, EPYC 7763 guest | Measurement |
| --- | --- |
| CPU, five separate runs pinned to one CPU | Median update p95 3.829 ms and sampling p95 10.442 ms across runs |
| Slowest CPU run | Update p95 18.597 ms, worst update 60.223 ms and sampling p95 45.288 ms |
| CPU storage | 587,488 B held of 591,488 B reserved including 524,288 B for depth, zero update and sampling allocations |
| Vulkan, llvmpipe with four available CPUs | 2,064,384 codes agreed with CPU including 4,267 contacts in every run |
| Three validation runs, device p95 | 63.313, 5.726 and 6.668 ms, maximum single command 248.144 ms |
| Vulkan buffer sizes | 2,957,484 B including the persistent 524,288 B depth buffer |

CPU timing covers page choice, invalidation and raster together, then
all 86,016 samples separately. It excludes constructing the scene,
making captures and checking the reference. The reported CPU storage
is the atlas alone. Vulkan device timestamps cover the submitted work.
Metal timestamps also include a result blit. Compilation, allocations,
CPU uploads and CPU readback are outside device timing. The first run
has a large outlier. This shared software host cannot establish
MacBook Air latency, physical GPU cost or display pacing.
