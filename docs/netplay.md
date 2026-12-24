# Replicate an authoritative position

The [public API](../engine/netplay.blood) manages one authoritative state and one prediction stream per peer. The [arena](../examples/consumer/prism/peer_route.blood) is an independent headless game with two isolated clients. Packets are versioned JSON strings. The transport moves strings between endpoints, with no shared prediction state or developer commands.

## Run the two-client route

Use Blood 0.0.19. Run `blood run rakt.bench` in the repository or `blood run prism.peer_route` in the [exported standalone game](visibility.md). The suite includes the complete client reports in the **Peer replay** row.

Each player submits 120 steps. A wall stops movement beyond ±36. The first player starts at −32, the second at 32. Both predict without wall information. The server applies the game's movement function to accepted steps, and each client replays its unacknowledged suffix after each newer snapshot. The game also computes a direct local replay of all inputs with the wall enabled. The two predicted, replicated and replayed positions must agree at 12 and −12.

Player two joins at tick 17. Delivery takes one to five ticks, inducing reordering. A deterministic loss pattern drops about one in seven packets plus a blackout on link one at ticks 62–67. Its session changes at tick 65 and input resumes after a new snapshot. After tick 170, a reliable one-tick tail drains pending inputs. The full run lasts 200 ticks.

| Measurement | First player | Second player |
| --- | ---: | ---: |
| Local, predicted and host position | 12 | −12 |
| Same-tick input responses | 120 | 120 |
| Maximum unacknowledged commands | 7 | 7 |
| Dropped packets | 50 | 40 |
| Total submitted bytes | 26,718 | 25,330 |
| Peak submitted bytes in a tick | 168 | 172 |
| Largest correction after play starts | 10 | 10 |

A separate replay of the packet schedule gives 52,048 bytes, averaging 260.24 bytes per tick across both links, including dropped packets. The [first Linux check](https://github.com/notakshayp/rakt/actions/runs/51516210904/job/159209017013) confirmed the total, peak and 90 lost packets. It included the initial 32-unit spawn offset in the correction maximum. The current report separates that offset from gameplay corrections. Response here means that a predicted step changes state in the input tick, just like direct integration. Transport headers, session setup, rendering and wall-clock latency are excluded.

## Use the protocol

- Create an `authority` and a `client` with the same nonzero player ID and initial epoch 1. Send the first `snapshot` before accepting local input. Each coordinate is an integer in ±1,000,000,000. The demo replicates a single signed game axis.
- Call `predict` with a step in −4 through 4. Keep at most 64 pending commands. `input_packet` sends the oldest eight or fewer once per increasing tick. Retries can overlap an accepted prefix. The host rejects gaps and duplicate batches and only applies new commands. A session supports up to 4,294,967,295 commands.
- Route authenticated connections to their own streams. Pass the sender identity from the connection to `receive` and supply a pure authoritative movement callback. The host accepts one batch per tick before publishing its snapshot. Enforce ingress limits at the transport boundary. Neither gameplay entry point processes packets longer than 256 bytes. With one input and one snapshot the application submits at most 512 bytes per link per tick.
- Pass an optional other player and interest radius to `snapshot`. A remote actor outside the radius is absent. `correct` accepts only increasing snapshot ticks in this epoch. It reconciles local state and retains the two latest remote observations. `interpolate` accepts a blend factor in [0,1] for observations of the same remote actor. Gaps in interest break the pair.
- On reconnect, call `renew` at the host and pass its new session number to `reconnect` on the client over the session control channel. Retain the acknowledged sequence and pending inputs. The next full snapshot reopens prediction. Transport authentication, encryption, clock synchronization and connection setup remain the application's responsibility.
- The route uses a bounded in-memory packet queue. It measures protocol behavior under deterministic loss, without sockets or a public network service. Extend the movement and snapshot schema for other gameplay variables.
