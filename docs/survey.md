# Find and replay a defect in a seeded world

The [survey API](../engine/survey.blood) inspects a bounded series of observations supplied by a game. It has no graphics, clock or file dependency. The [bank fixture](../examples/consumer/prism/survey.blood) is a separate Blood consumer with two paths over stepping stones and a post visible only in a reflection.

## Reproduce

Run `blood run rakt.bench` at the repository root with Blood 0.0.19. The **Headless bank survey** and **Bank replay** rows include the coverage, elapsed nanoseconds and a replay check. For raw JSON, use the [export instructions](visibility.md) through the change to the standalone directory, then run

```sh
blood run prism.survey_bank --release
blood run prism.survey_case --release -- 45 2 37 6 2 7 3
```

The second command takes a seed, route, final tick and the reduced list of inputs. It reproduces a missing reflection on the lower plane. Look for state 6273 at x = −1759 mm, pass 1, object 2, `expected_visible=true`, `selected=false` and `introduced=16`. Change the first input to 8 to check rejection with exit code 2.

Run `blood run prism.survey_case --release -- 45 2 37 3` to try the correctly scheduled last input on its own. On [c2918a8](https://github.com/notakshayp/rakt/commit/c2918a87f52c200f0e263662cef9b9675edd9679), this exited 0 at state 3 and x = −1765 mm with the same failure bit. It now exits 2 and prints `Replay inputs do not reproduce the recorded observation.` to stderr. The reduced window above and the full 38-input history both reproduce the same observation. The CLI accepts any scheduled suffix that produces that observation.

For a replaced game rule, run `blood run prism.survey_rule_change --release`. Both asset sets reach the same pose at seed 47, route 2, tick 37. The before asset set lacks the outward marker (rule 701). The after set restores it and omits the return marker (rule 702).

| Same pose and input | Before the comparison fix | With the fix |
| --- | ---: | ---: |
| Previous and current masks | 64 / 64 | 64 / 64 |
| Introduced and cleared masks | 0 / 0 | 64 / 64 |
| Replayed inputs for rule 702 | None | 8 4 9 5 |
| Exact repeats | 0 | 2 |

With Blood 0.0.19 the baseline comparison exits 1 with no replay. The fixed comparison exits 0 with the shortest matching suffix starting at tick 34. To reproduce the before result, export [4568b0b](https://github.com/notakshayp/rakt/commit/4568b0b01923dda116238eb53ff0306991c10201) and copy only `prism/survey.blood` from this revision into that export. Find the check under **Bank rule replacement** in the shared report. The asset markers are controlled fixture faults. The result covers deterministic regression and replay on the CPU.

The survey visits 24 seeds × 4 routes × 48 ticks, with 2,304 camera observations and 2,304 reflected observations. It compares a clean generator and a generator with seven asset defects at matched poses. The clean generator must produce zero findings. Each planted failure occurs on route 2 at tick 37. The reducer tries suffixes starting at tick 37, then 36, then 35 and 34. The game starts each replay from rest. It remembers its last four movement inputs and uses them to position the camera. Only the last attempt reproduces the entire observation. The test then repeats it twice.

| Seed | What changes | Failure bit | Inputs at ticks 34–37 |
| ---: | --- | ---: | --- |
| 41 | Prop sits 80 mm above its support | 1 | 2 7 3 8 |
| 42 | Adjacent tile edge is 7 mm higher | 2 | 3 8 4 9 |
| 43 | Both lanes lose a crossing | 4 | 4 9 5 1 |
| 44 | Missing collider under the probe | 8 | 5 1 6 2 |
| 45 | Camera list used for the reflection | 16 | 6 2 7 3 |
| 46 | Nine target layers exceed 700,000 bytes | 32 | 7 3 8 4 |
| 47 | Required game marker is absent, code 701 | 64 | 8 4 9 5 |

## Integrate a game

1. Validate a `rakt.survey.Plan` with `size`. Use `visit` for each index. Seeds vary slowest, ticks fastest. The maximum is one million probes with up to 256 ticks per route. A zero dimension, overflow, exhausted index or excessive request returns `.None`.
2. Record `Observation` for each probe. Supply the actual game input and state token plus camera position, yaw, pass, object, geometry gaps, reachability, collision, expected and selected visibility, resource use and an optional custom error code. Use fixed units and stable IDs across builds. Only submit complete observations. Generate the visibility reference independently of the optimized selection.
3. Call `failures` with the tolerances and byte budget. More than one bit can be set. The threshold comparison is strict. Code zero means no custom violation. A nonzero code identifies a game-owned invariant. All custom codes share bit 64, so inspect the recorded code to distinguish them.
4. Compare a saved observation from the previous build with a current one using `compare`. A key, input, camera, pass or object mismatch returns `.None`. Inspect the introduced and cleared masks. When a nonzero game rule code replaces a different nonzero code, bit 64 appears in both masks. The old rule cleared and the new one was introduced at the same pose. An unchanged code stays out of both masks. Keep previously failing samples as regression tests, including their generated inputs.
5. Use `reduce` on a failing observation, get the first tick to try with `start`, replay the suffix from the same reset state and call `trial` with the resulting observation. Stop on the first match. Exhaustion without a match marks a failure to reproduce. This finds the shortest contiguous suffix ending at the recorded failure, with no assumption that increasing input length preserves a match.

The fixture checks a small deterministic bank, a vertical probe through disjoint columns and a known camera range. It measures logical target bytes. It cannot certify arbitrary terrain, general collision accuracy, GPU rendering or physical device memory. Elapsed time spans the two generators, checks, reduction and repeats, excluding compilation, process startup and JSON output.

## Recorded regression

[Linux run on 817e080](https://github.com/notakshayp/rakt/actions/runs/51514209232/job/159202553944) completed 4,608 pose pairs, seven reductions and fourteen repeats in 17,012,243 ns. The independent replay process emitted state 6273 with the expected post missing. The consumer now holds that exact observation as a previous-build fixture. It checks every field against the replay, then compares the independent-list generator to that recording and requires only bit 16 to clear. The sweep time is one Linux runner sample.
