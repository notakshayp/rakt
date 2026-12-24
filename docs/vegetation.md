# Vegetation on a streamed hillside

[Firn](../examples/vegetation/firn/alpine.blood) supplies a valley, a treeline and a snowy crest. It paints four original cutout textures in Blood, chooses the plants for each biome and marks the trail and resting places. Rakt places and streams their roots, selects instances, bends the visible plants and renders depth-tested CPU images.

## Place a field

1. Pass a `rakt.plants.Garden` to [`open`](../engine/plants.blood). Width and depth are multiples of 8 metres from 8 through 400. A row-major lattice has `(width+1) × (depth+1)` vertices, X first. Store signed centimetres at each vertex. The low-X, low-Z vertex of a cell supplies its moisture percentage and nonzero biome bits. Ground contact uses the two triangles that meet on the diagonal between the high-X and high-Z corners.
2. Supply up to eight species. Each has a biome bit mask, density per thousand proposals, spacing, elevation interval, maximum grade in percent, moisture interval, height, width, trunk radius, wind and bend strength, and color. Grade is the length of the local triangle's height gradient times 100. Sizes are centimetres. Exclusions are horizontal discs in the same coordinates.
3. Add authored pins with unique positive 31-bit IDs. They keep their chosen species and X/Z even inside an exclusion or unsuitable biome. The engine grounds them, reserves space around them and sets the high ID bit. Two explicitly authored pins may overlap. Their identity is independent of array order.
4. Use `scatter(field,id)` for a single 8 m patch, numbered from zero in X-major row order. It returns the accepted roots, a placement checksum and rejection counts. The checksum includes patch, ID, species, horizontal position and exact grounded height. Proposal IDs encode the absolute half-metre square and species index. Keep species ordering fixed for a save.

Each species makes one seeded proposal per 50 cm square, subject to density. Eligibility precedes spacing. A candidate only survives if no eligible higher-priority neighbor lies closer than the larger of their two spacing distances. Solid trunks precede soft growth. A seeded rank and then the stable ID break ties. Even a rejected neighbor participates, which bounds the search to the maximum spacing (at most 3 m). Each patch regenerates this border independently. This rule can leave extra space in dense groups.

## Stream, move and draw

[`start`](../engine/plant_stream.blood) takes ownership of the field and reserves an [instance pool](instances.md) of the requested capacity. Use `load_patch` and `release_patch` to manage the resident set. Capacity errors reject the entire arrival before changing the pool. Treat the stand's field and root list as read-only. Unloading can change the dense slots. Use IDs for saved references.

`contact` tests a horizontal actor disc at its current height against resident upright trunk cylinders, returning the lowest intersecting ID. Unloaded plants do not participate. Wind, bend, culling and detail leave collision unchanged. `motion` computes a world-space tip offset. Wind phase follows the root position and ID. The nearby actor deflects flexible growth away from its center with a smooth falloff. The squared height weight leaves every foot anchored.

Give [`draw`](../engine/plant_draw.blood) a standard `rakt.spatial.begin` or `scaled` view, the stand, a card per species and weather. Use `cutout_mips` on a square R8 texture at least four pixels wide. The foot is on row zero. The renderer uses per-view `rakt.instances.select`, verifies IDs against the dense roots, then draws nonempty species and detail groups. Equal depths resolve by stable ID. A transparent sample never updates depth or ID.

The finest image is the full-detail control. In adaptive mode, projected height blends the first two cutout levels across 14–24 pixels and the next two across 6–12. [Complementary coverage](reduction.md#render-the-transition) selects the level per pixel. Decorative plants also fade from full coverage at five pixels to zero at one. All hand-placed plants and solid trunks retain their finest alpha silhouette and full density as their shading changes.

The cards face the camera and use constant reciprocal depth at the foot. A foot behind the near plane rejects its whole card. This is an opaque CPU cutout path. It measures CPU batch counts and draw time. It does not measure Metal performance or model bending of solid collision shapes.

## Reproduce

Run `blood run rakt.bench` at the committed checkout with Blood 0.0.19. The **Vegetation** row embeds the JSON report and writes eight PNGs to the run directory. To run just the [standalone game](../examples/vegetation/firn/main.blood) in a temporary SDK export, use the following commands.

```sh
set -e
stage=$(mktemp -d)
git archive HEAD examples/vegetation examples/consumer/kit | tar -xf - -C "$stage"
game="$stage/examples/vegetation"
cp -R "$stage/examples/consumer/kit" "$game/kit"
git archive HEAD LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal | tar -xf - -C "$game/kit"
cd "$game"
blood check
blood test
blood build firn.main -o firn-walk
./firn-walk
```

The [walk checks](../examples/vegetation/firn/checks.blood) cover 27 uphill poses, unload all patches, then replay those poses downhill with reversed arrival order and matching wind times. Each pose checks a full and adaptive 320 × 180 render. The return must match all 32 placement CRCs and all 27 adaptive RGB and object-ID CRCs. A second seed must change the first patch. Loaded roots are checked against a separate terrain interpolation. Nearby roots across seams are tested for spacing violations. At the trail tree, a cylinder hit, a clear path and a probe above the crown must agree on both legs.

The silhouette test counts solid and authored control pixels lacking the same adaptive object within one pixel along both axes. It allows at most one missed pixel per thousand, including occlusion changes due to foreground grass. The suite also checks the two detail transitions and the density ramp at 0.025 pixel increments. Nearest-rank p95 covers selection, grouping and drawing. Terrain generation, comparison, PNG encoding and patch loads are outside that timer. Resident bytes include the reserved 48-byte rows and peak 16-byte visible members as separate metrics. Peak RSS comes from the standalone game process after compilation.

## Firn results

[Linux run](https://github.com/notakshayp/rakt/actions/runs/51533278621/job/159264462139) at `6635bb5`. The [machine-readable report](evidence/firn.json) includes tile and image checksums, filter counts and measured costs. The images came from [the original walk](https://github.com/notakshayp/rakt/actions/runs/51532239350/job/159261068575) at `daece87`. The isolated executable returned identical tile and image checksums.

| Test | Observed |
| --- | --- |
| Placement | 1,553 roots including 21 authored. Hash 1036160948 matched after reordering all 32 tiles. |
| Biome rules | 2,140 biome, 471 elevation, 599 moisture, 1,217 slope, 235 clearing and 22 authored-spacing rejections |
| Ground and seams | 11,708 height checks, 4,266 neighboring pairs and 197 seam rejections. Zero floating roots or spacing violations. |
| Return | 27 of 27 adaptive images matched, with a different first dense ID at every pose |
| Movement | 10,543 pixels changed in wind and 2,398 differed when adding the actor. All 66 trunk probes passed. |
| Detail | 5,586 mixed instances and 12,924 density fades over 54 frames |
| Silhouette | 8 of 648,954 protected control pixels missed the one-pixel neighborhood (0.00123%). Adaptive coverage changed the object ID at 30,914 pixels in total. |
| CPU submission | 27,222 selected instances, 480 batches and a peak of 10 batches per frame |
| Residency | 944 live roots at peak, 288,000 reserved row bytes, 11,648 peak visible member bytes, 5,460 mask bytes |
| Linux process | 6,864,896 bytes peak RSS. 1.461 ms draw p95. 0.308 ms slowest patch load. |

| Pose | Full detail | Adaptive detail |
| --- | --- | --- |
| Meadow | ![Meadow at full density](evidence/firn-full-0.png) | ![Meadow with density fade](evidence/firn-live-0.png) |
| Treeline | ![Treeline at full density](evidence/firn-full-13.png) | ![Treeline with density fade](evidence/firn-live-13.png) |
| Summit | ![Summit at full density](evidence/firn-full-26.png) | ![Summit with density fade](evidence/firn-live-26.png) |

The planted grass across the lower center of the trail moves with the wind, then bends away from the actor.

| Calm | Wind | Wind and actor |
| --- | --- | --- |
| ![Still blades](evidence/firn-calm.png) | ![Wind pushes the blades](evidence/firn-gust.png) | ![Bent grass on both sides](evidence/firn-live-0.png) |
