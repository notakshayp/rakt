# Connect the Mossfall waterfall

Part of [#3](https://github.com/notakshayp/rakt/issues/3). The waterfall generated sixteen separate quads. Each quad extended 2 mm into its neighbour and moved its top edge independently. The new ribbon computes a boundary once for both adjacent panels, including the vertex colours. Wider crests move through the curtain. The foot reaches 25 mm below the stream plane at Y = 0. Geometry keeps the original 64 vertices and 96 indices.

| Previous curtain | Joined curtain |
| --- | --- |
| ![Mossfall waterfall with alternating hard bands](evidence/mossfall-falls-before.png) | ![Mossfall waterfall with a continuous outline and gentler bands](evidence/mossfall-falls-after.png) |

These are actual 320 × 180 CPU colour diagnostics at tick 1,079 from the same camera on the automatic route. All 3,700 changed colour pixels belong to the waterfall in at least one capture. Among horizontal neighbours on the waterfall in both captures, 696 pairs previously jumped by at least 30 in one 8-bit colour channel. The joined curtain has zero such pairs. The CPU probe uses face colours. Metal interpolates the shared vertex colours during rasterization. Foreground Metal appearance and presentation timing still need an Apple Silicon walk.

## Reproduce

Use Blood 0.0.19 and the [standalone SDK export](mossfall.md#inspect-the-geometry). For each revision, run the route and use `prism-results/mossfall/pose-1079-color.png` for the last pose. The existing route also checks the shadow, reflection and main draw lists.

```sh
blood run prism.mossfall --release
blood run prism.mossfall_reach --release
```

In both exported projects run the boundary probe below. For the previous revision, export [13386a5](https://github.com/notakshayp/rakt/commit/13386a563cefec306b2709d05b1027278bb6b1f0) and copy only `prism/hollow_falls.blood` from the changed export into its `prism` directory to use the same probe with the original slot 8 generator. Expect exit 1 on the previous version and exit 0 on the joined version.

```sh
blood run prism.mossfall_falls --release
```

| Native Linux x86-64, 1,080 ticks | Previous | Joined |
| --- | ---: | ---: |
| Mismatched panel boundaries | 16,200 | 0 |
| Ticks with the entire foot below the stream plane | 0 | 1,080 |
| Vertices / indices | 64 / 96 | 64 / 96 |
| Camera triangles submitted | 10,773,658 | 10,773,658 |
| Reflection triangles submitted | 9,630,310 | 9,630,310 |
| Packed geometry submitted | 60,406,928 B | 60,406,928 B |
| Vertex-only submissions | 2,158 | 2,158 |

**Mossfall waterfall** in `blood run rakt.bench` independently checks both packed ends of all fifteen shared edges per tick, the surface crossing, and identical index bytes across animated updates. Both replays produced the same gameplay digest and the cue at tick 825. The blocked and clear inputs also matched. The foot stays at its original X position as the lip moves, preserving the route's draw counts.
