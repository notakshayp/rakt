# Mossfall courier detail during manual play

This is a regression for the [Mossfall route](mossfall.md) in [#3](https://github.com/notakshayp/rakt/issues/3). Near the courier's 64-pixel detail threshold, alternating W and S used to replace its mesh on every input. Manual play now keeps the selected mesh until projected size passes 72 pixels on approach or falls below 56 pixels on retreat. The first manual pose uses 64 pixels.

In the [standalone SDK export](mossfall.md), run the following with Blood 0.0.19.

```sh
blood test --engine native --release --show-output -k 'Mossfall manual courier detail'
blood run prism.mossfall --release
```

To reproduce the baseline, copy only `prism/hollow_detail_test.blood` to an SDK exported from [49ee331](https://github.com/notakshayp/rakt/commit/49ee331bbc0c534c9b06e129c58a59df77df9efe). The native fixture finds the boundary at route step 651, starts three steps back, and alternates W and S 24 times through the manual input handler.

| Observed on Linux x86-64 | Before | After |
| --- | ---: | ---: |
| Courier tier changes across 24 inputs | 24 | 0 |
| Full approach selects fine detail | yes | yes |
| Full retreat selects coarse detail | yes | yes |
| Automatic route camera triangles | 10,773,658 | 10,773,658 |

The test exits 1 against the baseline and 0 with the fix. The automatic 1,080-tick route reproduced all 55 files byte for byte, selected fine detail at the same 429 ticks and triggered the interaction cue at tick 825. This measures mesh selection and CPU replay output. Visible transitions and frame pacing still need a foreground Metal run.
