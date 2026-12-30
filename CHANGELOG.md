# Changelog

## Unreleased

* Split the [full suite](docs/benchmarks.md#split-the-suite) over several machines, kept `release/verify-` branches off the macOS runners and published a [release](docs/benchmarks.md#releases) for every passing build of main.

* Added [labels and PNG files for pictures of any size](docs/picture-labels.md) and moved the service room to them.

* Drew the [service room](docs/service-room.md) of The Last Crossing before and after the repair, on the CPU, with a check that the failed breaker can be found without color.

* The [PNG reader](docs/models.md#png-pictures) accepts gray, gray with alpha and palette pictures, with 1, 2 or 4 bits per pixel for gray and palette.

* Added [one benchmark report](docs/benchmarks.md) for the engine, game fixtures, agent transcripts and Mac rendering checks. The standalone Alpine Pass scene uses framebuffer-free projection, per-view mesh detail and index-only Metal uploads. Agents can inspect the fixed detail flight with `detail_inspect`.

* Made [Last Light](docs/last-light.md) the Mac default. Drag or use arrows for free look, press C to recenter and N to change lighting. Added buoy contact foam, a volumetric lighthouse beam, rescue audio, paired films and read-only MCP inspection. Ember remains available with `./rakt play ember`.
* Updated courtyard materials, added [windowed GPU timing](docs/platforms.md#courtyard-frame-pacing), skipped redundant drawable resizing and made display sync optional.

* Kept stationary courtyard geometry on Metal between frames, reducing sampled per-frame mesh uploads by 78.7%. [Measurements and costs](docs/platforms.md#measure-per-frame-mesh-uploads).

* Exposed game-owned indexed mesh submission, camera updates, window presentation and diagnostic capture in a separate [Metal example](docs/metal-consumer.md).
* Corrected Watch pause and resume hints after a human takes control.

* Added live Metal rendering and a CPU switch to The Fourth Bell. Static scenery uses indexed buffers. The [camera sweep](docs/detail.md) demonstrates detail selection independently.
* Fixed GPU texture row stride and removed window setup from the replay capture utility. Added world normals and sun visibility to agent captures.
* Ember replay failures identify the exact progress field and scalar values. Framebuffer tests now check all four corners, empty draws and offscreen rectangles.
* Every pull request now includes a reproducible demo.

* Added photo mode to the Mac courtyard, Watch, replay CLI and MCP. It uses the same simulation tick for every lens sample.
* Added depth, surface ID and base color views to MCP and replay capture. The independent client checks each image across both transports.
* Added direct Metal device discovery, triangle readback and an offscreen comparison with the CPU courtyard on Apple Silicon.

* Added a playable first-person courtyard, a monsoon gorge, software 3D rendering, bell and footstep synthesis, Lookout.app, pixel picking, voice inspection and a reversible gate repair. Existing format 1 tapes still replay. Newly written marks include an optional `lookout` field.

## v0.0.1-prealpha.1

* Added the demo gallery, gravity and floor response, collision views, offline PCM mixing and MCP audio capture.

* Added the Watch viewer, replay takeover, frame notes, agent replies and a Linux headless target.

* Added the CPU framebuffer, PNG capture, AppKit playback and synthesized pickup sounds. The Devanagari-inspired headline is now the primary mark.
* Added independent stdio and CLI tests, rewinding and per-tick verification of Gate and Ember. Recordings use format 1 and simulation revision 1.
* Bootstrapped the MIT project and pinned Blood 0.0.19.
