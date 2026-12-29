# Preview a Valley graphics preset

Part of [#328](https://github.com/notakshayp/rakt/issues/328). A game can look up an authored render and detail tier through `rakt.quality.preview_settings`, draw it, then call `select_settings` only after approval. Discarding the preview keeps the previous tier and timing history. Confirmation starts a fresh cooldown. An adaptive budget can drop below either approved tier and recover up to it. Choosing another preset sets new recovery limits.

| Current preset | Lower-cost preview |
| --- | --- |
| ![Valley with denser foliage at the current preset](evidence/valley-preset-before.png) | ![Valley with reduced foliage at the preview preset](evidence/valley-preset-preview.png) |

These are actual software-rendered captures of the same camera at tick 18. Both diagnostic PNGs are 320 × 180. The internal target widths are 640 and 320. They differ at 5,037 pixels.

Export the [standalone Valley game](valley.md) with Blood 0.0.19. Against the merged baseline [4c9a14a](https://github.com/notakshayp/rakt/commit/4c9a14aff128f34c371db54a24ed9410f5383b4a), run `blood run prism.valley_costs --release` to produce `prism-results/quality/30-fixed-18.png`. Run both cases below at this revision.

```sh
blood run prism.valley_costs --release
blood run prism.valley_preview --release
cmp prism-results/quality/30-fixed-18.png prism-results/valley-preview/before.png
cmp prism-results/valley-preview/before.png prism-results/valley-preview/rollback.png
cmp prism-results/valley-preview/preview.png prism-results/valley-preview/settled.png
```

| Native Linux x86-64 | Current | Lower-cost preview |
| --- | ---: | ---: |
| Target width | 640 px | 320 px |
| Software render target memory | 7,372,800 B | 1,843,200 B |

The current capture matched the original baseline byte for byte. Declining restores the same capture. Accepting the smaller preset selects render and detail tier 1. Invalid tier indices are refused. An attempted return to the heavier preset exceeds the demo's 5,500,000-byte target budget, so the game discards that preview and draws the accepted smaller preset again. The collision query matches. The full 640-frame comparison preserves all 32 captures and the gameplay digest.

To compare recovery, copy only `prism/valley_preview.blood` from this revision into a second SDK export at [2a977e1](https://github.com/notakshayp/rakt/commit/2a977e18e24b57068b761bcf03a4ba90fcf9bd6e). In each export run `blood run prism.valley_preview --release` and inspect `settled`. The demo accepts the smaller preset, draws the quiet view for 24 samples using its measured target bytes and supplied timing values, then returns to the same grove pose.

| Return to the grove at tick 18 | Baseline | Confirmed recovery limits |
| --- | ---: | ---: |
| Render and detail tiers | 0 and 0 | 1 and 1 |
| Camera target width | 640 px | 320 px |
| Allocated software target bytes | 7,372,800 B | 1,843,200 B |
| Settled PNG matches approved preview | false | true |
| Collision query matches | true | true |

The shared **Valley graphics preview** row checks the settled tiers, target bytes and capture identity. The baseline returns to the same image as the original high preset. With recovery limits, `settled.png` matches `preview.png` byte for byte.

The game owns the preview rendering, admission policy and confirmation. The target bytes count the software color, depth and object buffers for this frame. The demo measures neither GPU memory nor device frame time. Timed machine selection, a settings screen and device timing are still open.
