# Save during a cell transition

[Public API](../engine/saves.blood) · [Prism consumer](../examples/consumer/prism/saves.blood) · [Independent benchmark](../bench/saves.blood)

A save captures a snapshot with stable entity references, a world seed, per-cell edits and game fields. The destination can still be unloaded. Prism leaves cell 8 at tick 41 with cell 9 pending. After restart it loads cell 9, resolves post 13 at incarnation 2, revisits cell 8, restores object 23 from its seeded edit and consumes fuel. The current save and a migrated older fixture must reproduce all four events.

## Use the public API

Give `rakt.saves` a private, trusted save folder and a slot number from 1 through 999. Serialize writers per slot, including cancellation and recovery. Use a distinct slot for incompatible branches of a campaign.

1. Record a `State` with a positive game schema and a content ID. Store a reference by cell, entity and incarnation. Keep cell changes in application order with their own seed, object ID and signed value. A field is a unique name and a string. The game owns value parsing, world-generation rules and entity resolution.
2. Call `stage(folder,slot,expected_generation,state)` with 0 for an empty slot or the generation read by `load`. Stage validates and writes the candidate to a pending file. The game may call `cancel(mut ticket)` or `publish(mut ticket)`. Both verify the staged bytes. Publication checks the generation again and renames the pending file over the inactive side in the same directory, so only staging writes the payload. A successful receipt reports the new generation and committed byte length.
3. Call `load(folder,slot)` to read a detached candidate. The engine verifies the envelope checksum and slot identity. A torn envelope, checksum failure or invalid length on a regular file can fall back to the other committed generation. Pending bytes are never selected. The optional `recovery` field identifies an interrupted stage, invalid envelope, checksum failure or file size error. Older publishers could leave pending bytes that exactly match the selected committed file after interruption during cleanup. Reading that generation leaves the pending file in place and reports no interrupted stage. Unreadable slots and incompatible format, schema or content surface to the caller. Never fall back to an unrelated campaign.
4. Run game migration hooks on a copy of `candidate.state`. For each step call `migrate(mut candidate,move next)` with the next consecutive schema. Prism's hook upgrades `post-v1` to `post-v2` and renames `oil` to `fuel`. The original slot stays unchanged until explicit publication.
5. Validate game-specific values and references. Pass that diagnostic, or an empty string on success, to `restore(mut live,candidate,contract,game_error)`. The contract checks schema, content, seed and required fields. The live snapshot changes only after all checks pass. Errors identify the affected field, such as `references[0].incarnation` or `fields.fuel`.

The envelope covers format, slot, generation and state using CRC32 over the exact payload bytes. It detects accidental damage and provides no authentication. Limits are 1 MiB per encoded file, 1,024 references, 4,096 changes and 128 fields of up to 4,096 value bytes each. Identifiers allow 1–64 lowercase ASCII letters, digits, hyphens and underscores. The store uses two committed files and one pending path per slot. Atomic replacement offers process-interruption recovery on the local filesystem. Device loss, power failure during storage flush, concurrent writers and hostile storage are outside the test.

## Reproduce with Blood 0.0.19

Run `blood run rakt.bench` from a committed checkout. Its **Save recovery** check starts two separate processes and compares JSON diagnostics in `out/benchmarks/report.json`. For the isolated game alone, use a new staging directory on each run.

```sh
stage=$(mktemp -d)
git archive HEAD examples/consumer | tar -xf - -C "$stage"
root="$stage/examples/consumer"
git archive HEAD LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal | tar -xf - -C "$root/kit"
cd "$root"
blood check
blood test
blood run prism.save_interrupted
blood run prism.save_recovery
blood run prism.inspect_save -- prism-results/save-check 1
```

The writer publishes slot 1, publishes the frozen older schema into slot 2, verifies cancellation and rejects a stale generation. It deliberately exits after staging a new slot 1 generation, before publication. The reader recovers generation 1, migrates slot 2 and checks that invalid fuel leaves the live snapshot unchanged. It publishes two generations to slot 3, truncates the newest and verifies fallback. This models an interruption between atomic operations. It does not kill the filesystem during a system call.

Both processes report the committed v2 and v1 file sizes. The writer measures synchronous stage, publish and combined save time in nanoseconds. The reader times load through restore and load through migration and restore. Each is a single wall-clock sample including filesystem calls. Compilation, startup, event replay and diagnostic serialization are excluded.

Use `rakt.saves.inspect(folder,slot)` or the read-only `prism.inspect_save` command to diagnose a local slot. It returns JSON with the slot, generation, bytes, recovery reason, schema, content ID, tick, transition and collection sizes. On failure it reports the affected field. It never prints the saved game values or publishes a candidate.
