# Spillway

[Channel and buoyancy](../engine/water.blood) · [Optics and immersion](../engine/water_optics.blood) · [Game and route](../examples/consumer/prism/falls.blood)

## Reproduce

Run `blood run rakt.bench` with Blood 0.0.19 on a committed checkout. To inspect the game separately, [export Prism](entities.md) into a clean workspace and run `blood run prism.falls`. The JSON records the reaches visited, marker digest, maximum joint discrepancy, foam, downward speed, settled error, two lake entries, two exits and two shoreline crossings. View the cross sections in `prism-results/water` at steps 100, 500 and 740.

The test steps a floating cylinder 1,100 times at 100 Hz. A current carries it from the upper lake through a narrow river, over a one-metre drop into the lower lake and out to the ocean. Fifty-five timed CPU frames sample the same surface at 320 columns. A refracted ray selects the bed stripe and the distance in water attenuates each color channel. The marker is drawn from its simulated position. PNG output and state hashing are outside the frame timings. The buoyancy time includes the sample before integration and the two position checks afterwards.

## Public contract

- Call `rakt.water.channel` with an inlet and up to 512 consecutive reaches. Distances are metres, the channel runs along positive X, Z measures lateral distance and Y is elevation. End conditions become the next inlet automatically. Use level lake and ocean reaches, sloped rivers and downward waterfall reaches.
- Call `sample` with position, sampling radius and time in seconds. It returns the reference elevation, moving surface height, liquid depth, surface normal, current vector, foam weight, signed bank distance, immersion fraction and centre state. Off the bank the water depth and current vanish. Positions outside the channel length return no sample.
- Cubic interpolation joins reference levels, speeds and widths. The wave envelope and its first derivative vanish at both ends of every reach. The shared suite compares heights, depths, vertical currents and normals across the four joints. Falling water uses the channel slope and flow for vertical speed and foam. This models a continuous steep sheet. Detached spray and overhanging channels are outside this model.
- Call `advance` in steps of 0.1 to 20 ms. Density is relative to water. Gravity acts on the cylinder, displaced volume applies lift, wet drag follows the current and the bed bounds penetration. The game owns horizontal propulsion and all clock policy.
- Call `observe` once per sample to consume the transition at a listener's centre. Use `optics` with a ray toward the surface, distance through water and absorption per metre. A missing transmitted ray signals total internal reflection. The gain and low-pass frequency are mixer controls driven by the same immersion fraction.
- Call `reflected` independently for each planar body using the original resident store. The plane uses the reference level, leaving wave normals for shading. Falling sheets and dry banks have no planar pass. The same five-box scene as [the visibility route](visibility.md) must select only post 2 at the upper lake and IDs 1 and 2 at the lower lake. The test checks draw IDs independently of the cross-section renderer.
