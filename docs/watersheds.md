# Seeded watersheds

A [regional heightfield](../engine/watershed.blood) supplies the [terrain mesh, collision and drainage queries](../engine/watershed_tiles.blood). The [standalone Prism example](../examples/consumer/prism/watersheds.blood) switches between two recipes. Both cover a 768 m square across negative and positive coordinates.

| North Fork, seed 37 | Ice Basin, seed 911 |
| --- | --- |
| ![North Fork terrain, drainage and section](evidence/watershed-0.png) | ![Ice Basin terrain, drainage and section](evidence/watershed-1.png) |
| 224 m relief, erosion 80, landmark at 168 m | 341 m relief, erosion 32, landmark at 375 m |
| 913 stream vertices with 171 drops of at least 4.7 m | 923 stream vertices with 145 drops of at least 8.2 m |

Both views come from [the same game renderer](../examples/consumer/prism/relief_map.blood). Cyan traces streams to the two outlets. Yellow marks drops meeting or exceeding each recipe's waterfall threshold. Orange marks the pinned height in plan and along the central profile. The maps use the same horizontal extent and profile scale.

## Author a region

1. Build a `rakt.terrain.Recipe` with version 1, a seed, the signed world origin in metres, integer grid spacing and region and tile sizes in cells. The region is square, 2–256 cells per side. The tile size must divide its side exactly.
2. Set `relief_cm`, erosion strength (0–100), upstream sample count for a stream, waterfall drop threshold and snow line. Provide at least one outlet. Sea outlets are at zero elevation. Positive levels mark a terminal lake. Each landmark pins an exact height at a grid point. Radial brushes raise or lower terrain and can protect it from erosion. Outlet and pin coordinates are world metres on the lattice.
3. Call `open_region(move recipe)` to validate settings and fingerprint them. Call `generate(mut world,order)` with a permutation of all zero-based tile IDs. Tile IDs increase along X, then Z. An error leaves the old field intact. A landmark below the minimum height needed to drain returns `blocked_landmark`.
4. Pass `request(world,id,[])` for live data. Save the bytes returned by `bake(tile)`. To load later, call `request(world,id,bytes.view_of())` with a matching recipe. No generation is needed on that path. The WTR1 record contains a recipe fingerprint, tile ID, all overlapping vertices and CRC32. A stale or damaged tile returns an error. Checksums detect accidental changes only.
5. Use `sample(tile,x,z)` in world metres, `contact(tile,x,z,top,bottom)` for a vertical collision segment and `mesh(tile,surface)` for indexed triangles. Height and interpolated normal use the same diagonal as the mesh. Slope is rise over run. The closest grid point supplies drainage, upstream area in vertices, one-based outlet index, drop and the next downstream position. `vertex(world,index)` exposes the live row-major grid for diagnostics.

## Drainage and limits

Integer value noise and folded ridges are evaluated at world coordinates. The region assembles all overlaps before two thermal smoothing passes. A priority flood seeded at the outlets guarantees at least one centimetre of fall per nonterminal vertex. Each vertex picks its steepest downhill neighbor among eight directions. Flow accumulates in descending elevation order, then an incision pass scales the cut with upstream area and authored erosion. A second flood and routing pass produces the final drainage network. The heightfield includes a shared central difference at each vertex for seam normals.

This generator holds the whole bounded region during baking. It uses a static drainage model, one outgoing link per grid point and point sinks. Lake surfaces, animated water, undercuts, sediment transport and rainfall simulation are outside the model. Waterfalls indicate steep stream links. The map is a CPU diagnostic view with relief shading, channel paths, marked drops, a central pin and a west-to-east height profile.

## Reproduce

Run `blood run rakt.bench` with Blood 0.0.19 or use a separate game export.

```sh
set -e
stage=$(mktemp -d)
git archive HEAD examples/consumer | tar -xf - -C "$stage"
root="$stage/examples/consumer"
git archive HEAD LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal | tar -xf - -C "$root/kit"
cd "$root"
blood build prism.watersheds -o valley-check
for recipe in 0 1; do
  for order in 0 1 2; do
    ./valley-check "$recipe" "$order"
  done
done
```

Each process builds 16 tiles on a 97 × 97 vertex lattice. Order 0 runs forward, 1 in reverse and 2 in a fixed shuffle. The forward route writes `watershed-0.png` or `watershed-1.png`. Within a recipe, all runs must agree on a canonical checksum of tile checksums and catchment counts. They check every downhill link, 1,176 shared-edge positions and 18,432 vertical contacts against centroids of the actual packed triangles. Each tile must round-trip through a fresh metadata-only region. The other recipe must reject it.

Read the six **Watersheds** rows in the JSON data. `generate_ns` covers terrain construction and hydrology. `live_ns` totals 16 tile extractions. `baked_ns` totals 16 in-memory decodes including validation. `peak_rss_bytes` is the process high-water mark after validation and before map rendering. This includes the runtime and verification buffers. It can stay constant for different orders.

## Linux measurements

[Shared portable run at `cbbba7189e36`](https://github.com/notakshayp/rakt/actions/runs/51517698556/job/159213845922), x86-64, Blood 0.0.19. Each row records a single process. Catchment sizes count vertices draining to the sea and lake respectively. Each set of 16 baked tiles used 280,256 bytes.

| Seed | Order | CRC32 | Sea / lake | Build ns | Live ns | Baked ns | Peak RSS bytes |
| ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 37 | Forward | 3705680179 | 1072 / 8337 | 3949208 | 78291 | 234474 | 4292608 |
| 37 | Reverse | 3705680179 | 1072 / 8337 | 3923760 | 79565 | 239263 | 4292608 |
| 37 | Shuffled | 3705680179 | 1072 / 8337 | 3973325 | 77303 | 234471 | 4292608 |
| 911 | Forward | 833847453 | 3597 / 5812 | 3956151 | 73042 | 235331 | 4292608 |
| 911 | Reverse | 833847453 | 3597 / 5812 | 4024019 | 75597 | 249148 | 4292608 |
| 911 | Shuffled | 833847453 | 3597 / 5812 | 4139793 | 78271 | 234510 | 4292608 |

The benchmark saves the two map files alongside the reports and compares the bytes with the images above. The standalone command prints one JSON object per successful run. Its `stats` fields include the table values, byte counts, checks, stream counts and drop counts. A failed check returns a short diagnostic and a nonzero exit status.
