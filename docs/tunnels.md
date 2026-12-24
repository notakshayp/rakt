# Carve a tunnel and reopen the level

[Volume API](../engine/volume.blood) · [Prism client](../examples/consumer/prism/tunnel.blood) · [Shared check](../bench/tunnel.blood)

## Walk both directions

Run `blood run rakt.bench` with Blood 0.0.19. To inspect the two processes independently, follow the [standalone export](visibility.md) through the change of directory, then run

```sh
blood run prism.tunnel_write
blood run prism.tunnel_read
```

Use a new directory for each writer. It refuses to replace an existing `prism-results/cave-v1.json`. The reader creates the original field again, loads only the versioned edit stream and checks that a different generator version cannot apply it.

The corridor has a floor at y = 0, a roof starting at y = 4 and a rock wall spanning z = 10 through 21. The client walks a two-cell-wide, three-cell-high body forward and backward from z = 8 and z = 23. A passage needs a floor and six clear cells at every step. The two center pixels must show the same obstruction as the occupancy test within 0.000001 reciprocal metres. For an open tunnel both cameras must see through the center. Each incremental color, ID and depth image must match a fresh mesh of all four tiles.

| State | Changed cells | Rebuilt tiles | Clear steps forward / reverse |
| --- | ---: | --- | --- |
| Base wall | 0 | All | 2 / 2 |
| Cut passage across z = 16 | 72 | 1, 2 | 16 / 16 |
| Seal z = 15 | 6 | 1, 2 | 7 / 8 |
| Reopen | 6 | 1, 2 | 16 / 16 |
| Restart and replay | 84 edits to cells | All on load | 16 / 16 |

The seal changes the last layer of tile 1. Tile 2 must lose its newly hidden boundary faces. An unchanged neighboring voxel can need a different mesh. The test also checks a two-cell shared-face case explicitly.

## Supply another terrain

1. Build the base in X-fastest order. One occupancy cell spans one metre. Each extent must be a positive multiple of eight, at most 128. Set a nonzero generator version and a seed. A different base recipe needs a new version. The loader cannot recognize changed content mislabeled with the same version.
2. Submit half-open `Edit` boxes to `apply`. A box can touch up to 4,096 cells. Rejected edits leave the field intact. Setting occupied cells to solid again is a no-op. The history stores at most 1,024 effective operations. `sample` returns an unknown value outside the field.
3. Call `mesh` for the returned dirty tiles only. Each inspects 512 cells and immediate neighbors to produce exposed quads with outward winding. Use triangles ABC and ACD. Both the rendered surface and the collision query read the same occupancy. No interpolation or smooth surface fitting is applied.
4. With each derived query save the result of `watch` for all tiles it reads, including halos. Use `fresh` before reuse. The client invalidates navigation, plant clearance and the water channel on each edit, nine invalidations in total. The two untouched approaches remain valid. The game recomputes queries from occupancy. It owns the navigation and flow rules. Discard all stamps when unloading a world.
5. Store `edits` atomically and use `replay` against the original generated field. A failure never mutates the active world. The journal contains layout, version, seed and boxes. It excludes base voxels, mesh buffers and derived caches.

The update times include occupancy changes, marking and reconstruction of the two CPU surfaces. They exclude startup, the full-mesh comparison, rasterization and file I/O. This test is a block volume with axis-aligned walking. It does not establish GPU frame pacing, fluid dynamics or swept character behavior.

[Initial Linux run](https://github.com/notakshayp/rakt/actions/runs/51517562331/job/159213397593) produced ten matched view pairs and a 252-byte journal. Cut, seal and reopen took 80,354, 71,832 and 66,795 ns. The follow-up adds the nine query invalidations as a separate gate.
