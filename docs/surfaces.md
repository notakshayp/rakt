# Local surface state

[Catalog, simulation and impact filtering](../engine/surface.blood) · [Shading](../engine/surface_light.blood) · [Slabs](../examples/consumer/prism/slabs.blood)

## Use a surface

1. Create a catalog of up to 4,096 materials. Give each a unique positive ID and a revision. Increase the revision when changing the recipe or texture content. Scalars use thousandths in 0–1,000, except strength, which uses author-defined damage units in 1–1,000,000,000. Set impact_clip to a game recording ID. Zero is silent.
2. Each object stores a Local with the stable surface ID, revision, instance ID, wetness and damage. Call resolve for effective properties. Moisture darkens the tint, smooths the surface, reduces friction, bounce and ignition, and dampens the impact. Damage raises roughness and reduces strength and restitution. These coefficients are design defaults. Calibrate the base values for the game.
3. Use plain for the untextured default. For textured surfaces call bind once on three matching [typed mip chains](mips.md). Use sRGB color with linear alpha, a linear tangent normal and linear ambient occlusion, roughness and metalness in RGB order. Use sample with the local state, chart UV and a fractional LOD in texel octaves. The result modulates base values. A metalness of zero keeps stone dielectric. Missing charts and invalid recipes fail explicitly.
4. Call shade in tangent space for one light and ambient illumination. The portable reference uses GGX, Schlick visibility and Fresnel, then composites linear RGB over the supplied opaque background. Sort transparent samples back to front. Supply a scene-linear background and apply tone mapping afterwards.
5. Apply contact to the collider before inserting it in the physics world. When state changes, refresh the coefficients before the next simulation. Use the contact impulse and impact_clip to select and scale a game-owned mono recording. Pass normalized samples to filter_impact with fresh Filter state for each voice. Retain it across chunks. Its one-pole response at the supplied clip's sample rate is gain × (1 − absorption) / (1 − absorption × z⁻¹). Wetness affects both level and frequency balance.
6. Save up to 16,384 local records in strictly increasing instance order. Store the versioned result atomically. Restore validates all IDs, revisions and state bounds before returning any records. The overlay excludes textures and shared material data.

## Reproduce

Run `blood run rakt.bench` using Blood 0.0.19. In a [fresh export](visibility.md), run `blood run prism.slab_write` followed by `blood run prism.slab_read`. The writer refuses to replace an existing overlay. The new process rebuilds the catalog and reads only local state.

The game checks two identical stone slabs, then wets the second to 900/1,000. It also probes damaged stone, bronze, glass, fractional filtering and a tangent normal. For each state it sums the 24 × 24 linear luminances rounded in units of 0.00001 and measures horizontal travel in micrometres over eight physics ticks after an oblique impact. It recovers the audio filter coefficients from two basis values across a block boundary and checks gain at DC and Nyquist in parts per million. Only the second slab should darken, slide farther and lose high frequencies. The complete readings must survive restart.

This test measures CPU shading, simulated contact and filter transfer. It does not play a recording or exercise a Metal shader.
