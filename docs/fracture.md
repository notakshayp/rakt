# Structural damage

[Public API](../engine/fracture.blood) · [Prism route](../examples/consumer/prism/bridge.blood) · [Shared check](../bench/fracture.blood)

## Reproduce

Run `blood run rakt.bench` with Blood 0.0.19. In a [fresh isolated game](visibility.md), run `blood run prism.bridge_write` then `blood run prism.bridge_read`. Use a new export on each run. The writer refuses to overwrite the two journals.

A bridge has two abutments (1 and 3), a central pier (2), two connected deck pieces (4 and 5) and a rail (6). One abutment is protected. A four-segment trunk (7–10) stands beside it. Timings take the maximum of eight live impact frames for the two cases, including collision lookup, damage propagation, path queries and event readback. They exclude setup, disabled-effects controls, serialization and replay.

| Tick | Action | Expected change |
| --- | --- | --- |
| 1 | Apply 1,200 to the 2,500-unit pier | Remaining strength 1,300. Deck still walkable. |
| 2 | Apply another 1,300 | Pier 2 releases. Deck 4 loses a required support, 5 follows its fracture group, and rail 6 loses its base. Walk and collision queries update immediately. |
| 3 and 4 | Apply 300 twice to the tree at either 950 or 2,650 mm | The wood has strength 800 with 25% prior damage. The low hit removes 7–10. The high hit removes 9–10. |
| 4 | Save and restart | Low leaves 1 and 3. High also leaves 7 and 8. Check every event and fragment against the original process. |
| 8 and 10 | Advance time | Four bridge fragments expire, then the one admitted trunk fragment expires. |

The effects budget holds five fragments for six ticks. The two routes discard three and one excess fragments. A replay with a zero budget must emit the same break events. A hit on protected piece 1 must leave the journal unchanged.

## Authoring contract

Supply 1–256 pieces in topological order and at most 1,024 unique links from earlier supports to later loads. Zero required links makes an anchor. Each piece gets a position in a game-owned horizontal grid, one non-overlapping half-open vertical interval in millimetres and a [local material](surfaces.md). Resistance is the resolved material strength rounded up. The game maps its collision impulses to integer damage. Repeated hits consume the remaining resistance. Any member breaking releases its entire nonzero fracture group. Protected anchors cannot be grouped.

Use `collider` for point contacts and `traversable` for floor and headroom checks. Cache invalidation can use the cell on each new break. The event vector is in causal order and bounded by piece count. Each hit visits every newly lost piece once. The worst-case scan is proportional to the number lost times total parts plus links. Fragment records describe birth and expiry. The caller handles optional drawing and fragment motion.

The journal retains at most 4,096 accepted impacts, a final tick and the fingerprint of the ordered structure, resolved strengths and budget. Restore rebuilds in a new world, rejects changed inputs, and replays accepted hits in order. It permits ticks up to 10¹² and at most 512 KiB of serialized input. Store it atomically. The support model uses a required count of live incoming links. It does not solve continuous beam stresses.
