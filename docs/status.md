# Verification journal

2026-12-23 · Apple Silicon · Blood 0.0.19. [M0](https://github.com/notakshayp/rakt/commit/9f8a799) passed an independent clean checkout build. M0.1 is the revision introducing [this transcript](evidence/investigation.jsonl).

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
mkdir -p out
(cd qa && blood build -o ../out/client)
./out/client > out/transcript
diff docs/evidence/investigation.jsonl out/transcript
```

The separate client launches both transports, initializes, lists the tools and compares 19 replies. Gate opens on tick 30. Ember wins on tick 138 in a 145-tick recording. Negative control `./rakt scenario run broken --json` must return exit 1 at tick 40 with the gate closed. Altering tick 9 is covered by a unit test. Blood lint has style advice about copy sizes and flags.

Next, draw the scenes and prove input ownership in a native window. Hardware graphics, audio, persistent editing, IPC attachment, third-party MCP compatibility and distribution remain unverified.
