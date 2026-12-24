# Tarn atmosphere

[Field](../engine/atmosphere.blood) · [Ray integration](../engine/atmosphere_volume.blood) · [History](../engine/atmosphere_history.blood) · [Valley game](../examples/consumer/prism/tarn.blood) · [Replay](../examples/consumer/prism/tarn_replay.blood) · [Shared checks](../bench/atmosphere.blood)

Tarn visits a lakeshore and the shelter ten metres east of it. Both observers see the same ridge, pines and water plane. The clock advances one solar hour per second. A weather front crosses over fourteen seconds.

## Reproduce

Run `blood run rakt.bench` with Blood 0.0.19 on a committed checkout. For just this game, export an independent SDK and run Prism.

```sh
stage=$(mktemp -d)
git archive HEAD examples/consumer | tar -xf - -C "$stage"
root="$stage/examples/consumer"
git archive HEAD LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal | tar -xf - -C "$root/kit"
cd "$root"
blood check
blood test
blood run prism.tarn
```

Read `prism-results/tarn/replay.json`. Alternate rows show the valley and shelter at 07, 12, 17 and 22 hours. For example, pair `valley-12.png` with `shelter-12.png`. The matching `-mirror.png` files contain the planar reflection before the game tints the lake. Each image is 320 × 180. The suite stores the same rows under **Tarn atmosphere**.

## Share one instant

```blood
let field = rakt.atmosphere.Field {seed:619,start_hour:7.0,hours_per_second:1.0,
    initial:.{cloud:0.49,haze_per_m:0.021,east_mps:4.0,gust_mps:1.1},
    transition_s:14.0,destination:.Some(.{cloud:0.74,haze_per_m:0.042,east_mps:9.0})}
let air = rakt.atmosphere.freeze(field,5.0) ?? return .None
let wind = rakt.atmosphere.wind(air,tree)
let gains = rakt.atmosphere.listener(air,camera.eye)
let settings = rakt.lighting.Settings {camera:camera,lights:[],air:.Some(move air),
    mirrors:[.{id:1,water_y:0.0}]}
let .Ok(frame) = rakt.lighting.capture(scene,settings) else { return .None }
```

Set `hours_per_second` to zero for a fixed sun. Hold the seconds argument constant to freeze wind and weather as well. The clock wraps every 24 hours. A destination requires a positive transition time. Freezing rejects invalid ranges, nonfinite inputs, negative time and more than 32 entries of any one volume kind.

- Weather blends with a cubic smoothstep. Regional discs blend in declaration order across X and Z. Spherical fog banks add extinction in inverse metres. Rain and cloud cover run from zero to one.
- Seeded gusts vary continuously with position and time. The moving cloud field uses the integral of the changing horizontal background wind. Tarn bends tree crowns with the local eastward component.
- `listener` returns separate wind and rain gain factors. A roof reduces wind speed to 12% and rain gain to 30% beneath its footprint. A slanting solar ray can still enter under the eaves. The replay records control values and does not play audio.
- Supplying `air` adds the sun to the scene's other lights and supplies exposure and ambient intensity. Leave the sun out of `lights`. With no atmosphere, the existing lighting settings still apply. Use `sunlight` for an explicit light query, `sun_path` for direct transmission through roofs and clouds, and `sky` for incident sky radiance before fog.

## Read the diagnostics

The ray marcher integrates sixteen strata of the first 96 metres in linear light. Cloud extinction varies across all three dimensions in the 12 to 28 metre band. Four more samples toward the sun estimate direct cloud transmission at each lit sample or surface. A separate rectangular roof test and surface contact shadows block the sun. Single scattering adds forward light shafts. This model uses prescribed cloud density and omits multiple scattering. Reflection rays start accumulating air at the water plane. All targets share the sun, clock and display transfer.

| Field | Interpretation |
| --- | --- |
| `visibility_m` | First 2% contrast crossing along +Z at eye height. The query samples to 256 m, independently of the 96 m rendering interval. |
| `shadow_x`, `shadow_z` | Projected offset in metres of a one-metre upright shadow. Three contact queries check the interior, far edge and opposite direction against a one-metre post. Both offsets are zero when the sun is down. |
| `wind`, `audio` | Local velocity in m/s, listener gains and shelter flag. |
| `light_path`, `shaft` | Sun transmission at the eye and integrated direct red radiance over the first two metres toward +Z. |
| `shadow_min`, `shadow_max` | Extrema of cloud transmission at 64 ground points across the valley. |
| `primary_checked`, `reflected_checked` | Uncovered pixels from four scanlines checked against independently constructed sky rays. One mismatched display code fails the replay. |
| `cpu_ns` | Wall time for both software targets, including rasterization, lighting and volumetric integration. |
| `packet_pixels` | Sky-only and volume probes decoded from the exact upload bytes on CPU. One display code of error per channel is allowed for float packing. |

Pass a projection and linear frame to `rakt.atmosphere.resolve`. Maintain a separate history per lens. The four-frame cap bounds slow changes. A camera change, field edit, seek, sudden movement of the sun or cloud field, or a sharp weather transition invalidates history. Depth and surface rejection and neighbourhood clamping come from the temporal resolver.

Each stability test jitters the sample locations inside the sixteen strata for twelve frames at 64 × 36. Read `raw_delta` and `resolved_delta` as mean absolute changes in linear luminance across consecutive frames. All 25,344 eligible samples must reuse history. A move between the two viewpoints and then a seed edit must each reset all 2,304 samples to the new measurement with age one.

## Read a replay

These measurements come from the [Linux replay at 433a070](https://github.com/notakshayp/rakt/actions/runs/51534689314/job/159269051449). The [geometry-aware check at ad7529f](https://github.com/notakshayp/rakt/actions/runs/51535935967/job/159273099030) passed the full route with these observations. The original daylight check failed because it assumed the valley observer always saw the sun. At 07 the eye is at X = 0 and the sun ray crosses the roof height at X = 7.76, Z = 1.04. That point falls inside the roof rectangle. The observer under the eaves looks along a parallel ray crossing the same height at X = 17.76, outside the rectangle. Check this geometry against the triangles before interpreting the shaft values.

| Hour | Valley / shelter range, m | Shadow X, m | East wind, m/s | Valley / shelter shaft |
| --- | --- | --- | --- | --- |
| 07 | 56.98 / 178.77 | −4.31 | 3.03 / 0.61 | 0 / 0.00186 |
| 12 | 44.12 / 139.81 | 0 | 5.55 / 0.73 | 0.03194 / 0 |
| 17 | 31.62 / 101.96 | 4.31 | 9.21 / 0.82 | 0.000016 / 0.000019 |
| 22 | 28.49 / 92.47 | 0 | 7.51 / 0.61 | 0 / 0 |

At noon the valley mean luminance change fell from 0.02992 to 0.01099. Under the roof it fell from 0.05052 to 0.02490. All eight trials capped history at four frames and discarded 2,304 samples on each of the two changes.

## Measure on Metal

On a graphical Apple Silicon Mac, coordinate a single timed run of `blood run rakt.bench -- --metal`. **Sky integration on Metal** builds a separate SkyCheck app. Each camera and time uses a matched sky-only control and a volume draw. The app checks one warm-up and three measured readbacks per case against full-precision CPU colours to within two display codes per channel. Inspect the three `sky_us` and `volume_us` command-buffer durations for each pair.

The [diagnostic shader](../examples/consumer/prism/tarn-volume.metal) draws one triangle per 64 × 36 sample, evaluating the same ray at all three vertices. It measures transfer through the sixteen prepared layers and display mapping. The CPU prepares cloud density, lighting, geometry and upload buffers. GPU durations exclude that work and readback. Portable runs check the packed inputs and explicitly skip the hardware measurement.

### Apple M5 comparison

The [standalone desktop run](https://github.com/notakshayp/rakt/commit/f440e952a0d5e65a1ec993c77e005bb6d465d23e) on Darwin arm64 with Blood 0.0.19 used the same atmospheric model, SkyCheck client, preparation and shader. All 110,592 pixel comparisons passed. The largest per-channel difference from the CPU reference was one code. Each table cell gives the median of three GPU commands from the [eight pairs](evidence/tarn-m5.json), in microseconds.

| Hour | Valley sky | Valley volume | Shelter sky | Shelter volume |
| ---: | ---: | ---: | ---: | ---: |
| 07 | 504 | 311 | 347 | 700 |
| 12 | 114 | 279 | 225 | 221 |
| 17 | 582 | 648 | 742 | 647 |
| 22 | 668 | 69 | 951 | 26 |

These are small 64 × 36 diagnostic draws. The volume path was slower at noon in the valley and at dawn under shelter. The three samples per cell vary substantially. Use them to confirm measured coverage of both paths. Estimating a frame budget requires a longer test at game resolution with preparation included.
