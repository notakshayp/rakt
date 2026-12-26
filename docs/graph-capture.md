# One indexed scene on two rasterizers

[Render graph](render-graph.md) · [Shader languages](shared-shaders.md) · [Linux requirements](linux-vulkan.md)

## Acceptance and limits set before measuring

- Feed the CPU and a validated software Vulkan device the same camera, vertices, indices and pass dependencies. Run both split and fused. Read back every pixel at 320 × 180 and 1280 × 720. Require zero differing RGB codes for the reference scenes, including edges. A one-code change in one visible triangle must be detected.
- Clear once, retain depth between groups and discard depth only after the final pass. Require reversed declarations to execute in dependency order. Count every pass and attachment. Reject unsupported requests, bad IDs, short lists, indices outside the mesh and unrepresentable inputs before upload.
- Allow one geometry buffer up to 128 MiB, one BGRA8 and one Depth32 target, and one four-byte readback per pixel. The executable profile spans 320 × 180 through 1920 × 1080 in integer steps. The upper bound for target and readback payloads is 24,883,200 bytes. Keep the logical traffic estimate separate from elapsed time and driver allocations.
- Write each vertex and fragment calculation once. Compile both stages as GLSL and HLSL on Linux and Metal where its compiler is present. Collect diagnostics from both streams. A build or validation error fails the check.

## Limits

This slice draws opaque, flat-colored indexed triangles. A software run checks the contract and the pictures. Measuring a physical GPU, running Direct3D 12, sampled materials and a live cross-platform scene remain separate work.
