# Indirect light in two rooms

[Field](../engine/indirect.blood) · [CPU and GPU comparison](../engine/probe_packets.blood) · [Metal integration](../platform/bounce.metal) · [Lantern](../examples/bounce/lantern/rooms.blood)

## Supply a scene

Create a triangle scene with [the lighting API](quay-lighting.md). A `rakt.lighting.Panel` describes a two-sided rectangle by its centre and perpendicular half edges. Supply linear emitted color, reflectance and one key light. An area sample sends a segment to the panel, checks visibility against all casters, and accumulates diffuse irradiance and a view-dependent glossy lobe separately. The first diffuse bounce uses the incident key at the centre of the panel times its reflectance divided by π. Emission adds to that bounce.

Use `field` with side 2, 4, 8, 16 or 32 for a square sample grid. Side zero is a direct-only fallback. Call `relocate` with up to 4,096 probes. Each probe takes a position, surface normal, outgoing eye direction and gloss from zero to one. A call to `integrate` spends at most the supplied ray count, distributing work round-robin. `layers` reports direct, diffuse and specular colors, sample count and age in update calls. `budget_stats` reports the epoch, total samples, steps and logical probe payload. One site holds eight triples of 64-bit values, a gloss coefficient and three counters, or 224 bytes. This excludes geometry and container overhead.

Change geometry with `replace`, the key or panel with `relight`, or the camera region with `relocate`. Each successful change resets all indirect samples and immediately recomputes direct light. This avoids interpolation across partitions, while a large edit can delay convergence. Thin walls participate as two-sided triangles. This is one-bounce lighting for one rectangular source. It does not recursively transport light between arbitrary meshes.

## Run Lantern

At a committed revision run `blood run rakt.bench` with Blood 0.0.19. The game compares a direct-only field, a 4-ray fallback, a 64-ray budget and a 1,024-ray reference per site. The budget addresses 32 samples per step across 64 sites. Error is the mean sum of absolute diffuse and glossy red-channel differences per site. CPU timings exclude captures and image encoding.

In the exported workspace, run `blood run lantern.route`. Inspect `progress.png`, `left.png`, `right.png` and `cave.png`. The four columns show direct light, indirect diffuse, glossy light and age. A wall separates the rooms. The game moves the panel, checks the unlit room, moves the wall, then moves the observer from open ground into a covered cave. No previously lit sample can survive the teleport.

```sh
set -e
stage=$(mktemp -d)
git archive HEAD examples/bounce examples/consumer/kit | tar -xf - -C "$stage"
root="$stage/examples/bounce"
cp -R "$stage/examples/consumer/kit" "$root/kit"
git archive HEAD LICENSE engine platform/cocoa.blood platform/device.blood platform/scene.blood platform/scene.metal platform/window.blood platform/bounce.blood platform/bounce.metal | tar -xf - -C "$root/kit"
cd "$root"
blood check
blood test
blood run lantern.route
```

## Verify the device

On an Apple silicon desktop run `blood run rakt.bench -- --metal` from the original checkout. The separate app compiles the kernel once per trial and tests both panel positions with 4, 64 and 1,024 samples per probe. CPU and GPU use the same float4 input layout and panel power. The GPU traces all indirect visibility rays. Every diffuse and glossy channel must match the equal-sample CPU result within 0.0005. A missing or nonpositive command time fails. Each record separates input, output and readback bytes. The GPU interval includes the blit into a verification texture and excludes compilation and CPU verification. A skipped device row supplies no GPU measurements.

### Apple M5 verification

The [desktop run](https://github.com/notakshayp/rakt/commit/f440e952a0d5e65a1ec993c77e005bb6d465d23e) used Blood 0.0.19 on Darwin arm64 and the same lighting implementation and Lantern consumer. All [six measured commands](evidence/lantern-m5.json) passed. The largest diffuse or specular difference was below 0.000001 against the equal-sample CPU reference, inside the 0.0005 limit.

| Samples per probe | Panel at −1 m, GPU µs | Panel at +1 m, GPU µs |
| ---: | ---: | ---: |
| 4 | 381.875 | 710.250 |
| 64 | 453.833 | 423.500 |
| 1,024 | 1,122.250 | 1,121.625 |

Each submission had 3,232 B of inputs, 2,048 B of output and 2,048 B for readback. These are logical buffer sizes. One timing per configuration does not establish a speedup at low sample counts. The separate CPU room test checked the thin wall and cave transition and reported no leakage.
