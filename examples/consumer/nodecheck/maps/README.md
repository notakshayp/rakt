# Studio maps

Original Rakt examples by Rakt Contributor under the repository MIT
license. The [tile builder](../maps.blood) creates all eight maps from
fixed arithmetic, gradients and seeded noise. It reads no image assets.
Run `blood run nodecheck.main --release -- --bake` in the exported game
workspace to regenerate the files under `prism-results/nodes`. The preview
reads the copies here so a material author only needs the data files.

Each PNG has 384 × 384 linear RGB8 pixels. Tiles 1 and 2 show fired clay
and its mortar normal. Tiles 3 and 4 are two water normal fields. Tiles
5 and 6 show green leaves and their veins. Tile 7 is the paint flake
layer, and tile 8 its normal. The preview reuses the existing Noto Sans
[subset and license](../../prism/type/LICENSE.md) for labels.
