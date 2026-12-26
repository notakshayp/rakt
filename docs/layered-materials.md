# Layered materials

## Targets set before implementation

Start with a MacBook Air. The existing plain route calls `rakt.surface.shade` directly. It must add **zero** branches, texture samples, allocations and extra shading calls. Keep that entry point, its input layout and its callers unchanged. A game opts into the new calculation when it authors a finish. Changing the picture quality must never change contact, simulation, saves or gameplay.

| Visual quality | Maximum overlays above a base | Maximum texture samples across the stack |
| --- | ---: | ---: |
| Economy | 1 | 4 |
| Air | 2 | 8 |
| Studio | 4 | 16 |

One sample means one logical filtered map read, including each sampled mask. A packed map is one read. These are admission limits, independent of the atlas filter's internal taps. The game declares reads before sampling. Refuse an oversize request, invalid data even under a zero mask, or a non-finite input. To reduce quality, submit a cheaper recipe explicitly. Start by dropping upper overlays and use constants in place of extra maps. Preparation and light evaluation must allocate no heap storage.

For **each** of 20 materials, require a mean absolute error of **at most 0.02** in scene-linear RGB against a separately sampled path trace. Render a 32 × 32 orthographic swatch and count every channel of every covered pixel once. Do not dilute the error with the background or apply exposure, clipping, tone mapping or gamma before measurement. The candidate integrates incident light directions. The independent reference samples scattering paths toward a studio environment or through glass to a lit backdrop. Turning off the studio lights must miss the same threshold on every swatch. Test individual features separately and check reflected plus transmitted energy under white illumination, excluding deliberate emission.

Report the CPU cost per feature against a plain sample, the number of paths and pixels, quality limits and allocations. Distinguish an offline demonstration from game performance. MacBook Air timing, shared shaders and matching results on graphics devices remain open until measured.
