# Multiplayer

[Links](../engine/netlink.blood) · [Sockets](../engine/netlink_udp.blood) · [Shared state](../engine/replica.blood) · [Example](../examples/consumer/prism/arena.blood) · [Check](../bench/arena.blood)

One player's computer or a server is the host. It decides what happens, and everyone else sees changes as they arrive. `rakt.netlink` carries encrypted messages, and `rakt.replica` decides what is worth sending.

![The host's whole room, and the part that one player is told about](evidence/multiplayer.png)

Left: the room at the host. Right: what the yellow player has received. The host never sends things outside the reach, so a changed game cannot reveal them.

## Try it on two computers

Export the SDK and build the example:

```sh
blood build arenacheck.main --release -o arena
./arena host 7777 60
```

The host prints a key. On each other computer, use the host's address, that key and a player number from 1 to 16:

```sh
./arena join 192.168.1.20:7777 KEY 1 60
```

Players here steer themselves and print what they measured. The host's firewall must allow UDP on that port.

## Connect

1. Make a random 32 byte identity for the host and keep it secret. Give players `public_key` of it, for example in an invitation.
2. A player calls `join` with that key and a ticket. The ticket travels encrypted. The host receives `Knock`, checks the ticket and calls `admit` or `refuse`.
3. Pass every datagram to `host_take` or `client_take`, and send what the flush functions return about 30 times a second.
4. Use `send` for state that a newer message replaces. Use `tell` for messages that must arrive once and in order. Both are split when they are large.

Each connection gets new keys from X25519 and HKDF, signed by the host with Ed25519. Every datagram uses ChaCha20-Poly1305. These come from Blood's standard library. Repeated datagrams are refused, and `Limits` caps packets, bytes, handshakes and links. The host stores nothing for an address until that address has answered once.

## Share the game

1. Describe each `Kind` with typed `Field`s. A range and a step decide its bits. Mark a field `secret` if only its owner may know it.
2. Keep one `View` per player. `publish` writes what changed for that player since the state they last confirmed. Near and heavy things go first when space is short.
3. Players pass messages to `apply`, and draw others with `sample` a little in the past.
4. Players send `order`s. The host takes one per step with `take`, so sending more does not make anyone faster.
5. For quick movement, run the same step on the player's side at once. When a state arrives, start from it and replay the orders in `unsettled`.
6. Keep a `Trail` of places at the host. `shoot` judges a shot by what its player saw, but never further back than the trail.

## Check it

The **Multiplayer room** row in the [shared suite](benchmarks.md) plays two 20 second games with 40 crates and one lost and restored connection each. Movement is predicted, so a player's own steps show at once. In an exported SDK:

```sh
blood run arenacheck.main --release
```

| Measured | 2 players, fair network | 16 players, bad network |
| --- | ---: | ---: |
| Lost packets | 2% | 8% |
| Delay each way | 25 to 35 ms | 50 to 90 ms |
| Changed, cut and foreign packets | few | many: 598 refused |
| Things that differ from the host at the end | 0 of 32 | 0 of 344 |
| Correction of own position, p50 / p95 / worst | 0.7 mm / 9 mm / 0.18 m | 0.8 mm / 16 mm / 0.72 m |
| Bytes a second for each player, down / up | 2,657 / 3,834 | 4,276 / 4,037 |
| Order made to result confirmed, p50 / p95 | 142 / 150 ms | 242 / 283 ms |
| Back in the game after reconnecting | 0.3 s | 0.85 s |
| Shots that hit whom the player saw | none fired | 98.9% of 639 |
| The same shots without looking back | none fired | 28.0% |
| Host network work in a tick, p95 | 12 µs | 0.17 ms |

Bytes include 28 for each packet's IP and UDP headers. Two more players joined over real sockets on one computer for three seconds. Times are from one core of a shared Linux x86-64 virtual machine.

## Limits

- The design of the handshake has not been reviewed by a security specialist. Have that done before you protect anything valuable with it.
- The large corrections come from pushing crates, which players do not predict.
- The host must be reachable. There is no matchmaking, relay or way through home routers yet.
- Sockets send over IPv4 only.
- A trail judges round targets. It does not check walls between the players.
- The older [position example](netplay.md) remains for its deterministic replay test.
