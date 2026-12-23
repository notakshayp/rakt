# Verification journal

2026-12-23 · macOS 27.2.1 arm64 · SDK 27.3 · Blood 0.0.19

| Revision | Test | Outcome |
| --- | --- | --- |
| [9f8a799](https://github.com/notakshayp/rakt/commit/9f8a799) | M0 clean local checkout | Built, launched and checked contact masks |
| [cc50a3f](https://github.com/notakshayp/rakt/commit/cc50a3f) | First agent | Nine tests and 19 calls matched across two processes |
| [0fed024](https://github.com/notakshayp/rakt/commit/0fed024) · [Clip](evidence/ember.gif) | CPU and native presentation | Thirteen tests, standalone app input, step, resize, shutdown and matched MCP image |

The [first Actions run](https://github.com/notakshayp/rakt/actions/runs/51350738107) expired waiting for a macOS runner. There was no test result. The workflow now splits Linux simulation checks from macOS packaging. On a headless host substitute `blood build rakt.headless -o rakt` and omit the window smoke test.

## Reproduce from a clean tree

```sh
blood check
blood test
blood build -o rakt
./rakt policy
./rakt doctor --json
./rakt scenario run gate --json --record
./rakt replay out/gate.rkt --verify
./rakt replay fixtures/ember.rkt --verify
./rakt scenario run ember --json
(cd qa && blood build -o ../out/client)
./out/client > out/transcript
diff docs/evidence/investigation.jsonl out/transcript
./rakt capture fixtures/gate.rkt 40
cmp out/gate-40.png docs/evidence/gate-40.png
./rakt play gate --smoke
```

The separate client launches both transports, initializes, lists the tools and compares 19 replies. Gate opens on tick 30. Ember wins on tick 138 in a 145-tick recording. Negative control `./rakt scenario run broken --record --json` must exit 1 at tick 40 with the gate closed. Run `./rakt capture out/broken.rkt 40` and open [the local comparison](evidence/compare.html). Altering tick 9 is covered by a unit test. Blood lint has style advice about copy sizes, capability declarations and flags.

For live PNG verification on macOS use the commands below. The window exits at EOF. The final response contains a game image. jq and base64 are optional verification tools.

```sh
./rakt mcp --project . --visible < fixtures/visible.jsonl > out/replies
jq -r 'select(.id==7).result.content[0].data' out/replies | base64 -D > out/mcp.png
cmp out/mcp.png out/gate-40.png
```

## Package a local game

```sh
mkdir -p out/Ember.app/Contents/MacOS
cp platform/Info.plist out/Ember.app/Contents/
blood build rakt.arcade -o out/Ember.app/Contents/MacOS/ember
codesign --force --sign - out/Ember.app
codesign --verify --strict out/Ember.app
open out/Ember.app
```

This local build uses ad-hoc signing. No distribution signature or notarization. The development CLI is separate. The next priority is an attachable observer with reconnect, followed by frame-linked conversation. [Limitations and tests](platforms.md) · [Roadmap](../ROADMAP.md)
