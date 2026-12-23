# Changelog

## Unreleased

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
