# Rakt benchmark report

**30 passed, 0 failed, 0 skipped**

Commit `72270f4ad86730052756bdca8a378d23c9826957` · Darwin arm64 · blood 0.0.19 (#54f5e63e, store vintage #c0ae8ad1)

| Check | Result | Observation |
| --- | --- | --- |
| Export | pass | Clean snapshot of committed HEAD |
| Engine | pass | Blood check and test |
| Build and policy | pass | rakt.main |
| Last Light | pass | Six poses, rescue at tick 390 |
| Replay · gate | pass | 40 ticks verified |
| Replay · ember | pass | 145 ticks verified |
| Replay · bell | pass | 360 ticks verified |
| Replay · panorama | pass | 540 ticks verified |
| CLI and MCP · investigation | pass | Matches the recorded transcript |
| CLI and MCP · flight | pass | Matches the recorded transcript |
| CLI and MCP · lookout | pass | Matches the recorded transcript |
| Mesh detail | pass | 10,000 bounds · median 42416 ns · p95 53167 ns · 0 selection allocations |
| Courtyard streaming | pass | 30 frames · 2768044 B resident · 222297 B uploaded per frame on average |
| Standalone consumer | pass | Blood check and test |
| Metal builds | pass | Prism and Alpine Pass from the isolated SDK |
| Prism indices | pass | Sky only, invalid update rejected, island restored byte for byte |
| Alpine · resident · 1 | pass | 7858965 triangles · frame 23594 / 34266 µs (median / p95) · GPU median 23055 µs |
| Alpine · culled · 2 | pass | 3567505 triangles · frame 22131 / 45115 µs (median / p95) · GPU median 20849 µs |
| Alpine · adaptive · 3 | pass | 877881 triangles · frame 19695 / 34783 µs (median / p95) · GPU median 17192 µs |
| Alpine · adaptive · 4 | pass | 877881 triangles · frame 19479 / 27257 µs (median / p95) · GPU median 18092 µs |
| Alpine · culled · 5 | pass | 3567505 triangles · frame 21568 / 46917 µs (median / p95) · GPU median 20269 µs |
| Alpine · resident · 6 | pass | 7858965 triangles · frame 25267 / 32546 µs (median / p95) · GPU median 24615 µs |
| Alpine Pass geometry | pass | Same triangle counts in reverse order, fewer with adaptive detail |
| Alpine Pass images | pass | Four poses · full matches the unculled reference · adaptive changes geometry |
| Last Light rendering | pass | Paired 720p captures and rescue control |
| Last Light · sunset | pass | 192 samples · GPU median 13063 µs · p95 17896 µs |
| Last Light · night | pass | 192 samples · GPU median 14177 µs · p95 19483 µs |
| Courtyard offscreen | pass | 30 frames · submission p95 4506 µs |
| Courtyard · sync on | pass | 2,160 frames · interval p95 47666 µs · 1364 over 33.3 ms |
| Courtyard · sync off | pass | 2,160 frames · interval p95 42349 µs · 410 over 33.3 ms |

A pass confirms the stated checks. Timing varies with hardware and load. Skipped checks have no result for this run.
