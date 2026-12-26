# Replay the last inputs

[Input window](../engine/input_window.blood) · [Gate example](../games/gate_window.blood) · [Issue #219](https://github.com/notakshayp/rakt/issues/219)

Keep recent logical controls in a fixed-size window. An input that falls out of the window advances the older simulation checkpoint one tick. Export one checkpoint and the remaining inputs in order so a developer can replay them in a new process. Recording a tick uses one preallocated slot. Freezing the window allocates the ordered list.

A game can call `rakt.core.input_window` with 1 to 600 slots, write with `remember_input` and copy with `recorded_inputs`. The game owns its checkpoint schema, deterministic step and validation. The stock gate example stores the starting tick, position and time the gate first opened. It checks the ending state after replaying through the ordinary gate step. The JSON contains simulation fields and input booleans only. Export is explicit and local.

## Reproduce with Blood 0.0.19

```sh
mkdir -p out
blood build rakt.headless -o rakt
./rakt crash-window demo out/gate-crash-window.json
./rakt crash-window replay out/gate-crash-window.json
```

The demo runs 3,601 ticks and keeps the final 120 inputs. The gate opens during that window on tick 3,530. Linux x86-64 output:

```text
{"ok":true,"checkpoint_tick":3481,"inputs":120,"bytes":8061}
{"ok":true,"checkpoint_tick":3481,"verified_inputs":120,"state":{"tick":3601,"x":110,"opened_at":3530}}
```

The [shared suite](benchmarks.md) runs both commands in separate processes. It checks that an invalid destination reports `write_failed`, the saved window still replays, and a truncated JSON file is rejected. Regular `.rkt` replays still use their existing format.

This slice covers a stock gate replay generated on request. Capturing after a live process trap and recording general game events are further work.

## Preserve a checkpoint across an interrupted write

Use a dedicated, trusted folder for one writer at a time. `checkpoint` validates an existing capture, stages it and publishes it through the [save store](saves.md). The store reuses a fixed pair of generations with CRC32 over the serialized payload. `recover` replays the most recent committed generation through the Gate simulation, with fallback on a damaged envelope or checksum. It reports the generation and any recovery reason. The capture format and the normal `replay` command are unchanged.

The shared **Gate crash recovery** row uses the following commands in separate processes. The writer probe stages an extra input, writes a separate fixture for the second publication and exits before publishing. A second probe damages the pending envelope and confirms publication is refused.

```sh
mkdir -p out
dir=$(mktemp -d out/gate-crash.XXXXXX)
blood build rakt.headless -o rakt
blood build rakt.checks.stage_gate_crash_probe -o out/gate-crash-stage
./rakt crash-window demo "$dir/first.json"
./rakt crash-window checkpoint "$dir/first.json" "$dir/store"
./out/gate-crash-stage "$dir/store" "$dir/next.json"
./rakt crash-window recover "$dir/store"
./out/gate-crash-stage "$dir/store" "$dir/next.json" --refuse-publish
./rakt crash-window recover "$dir/store"
./rakt crash-window checkpoint "$dir/next.json" "$dir/store"
./rakt crash-window recover "$dir/store"
printf '%s' '{"crc32":' > "$dir/store/slot-1-0.json"
./rakt crash-window recover "$dir/store"
```

| Recovery step | Generation | Ending tick | Reason |
| --- | ---: | ---: | --- |
| Writer exits after staging | 1 | 3,601 | `interrupted` |
| Publication refuses the damaged pending file | 1 | 3,601 | `interrupted` |
| Replacement is published | 2 | 3,602 | — |
| Test truncates generation 2 | 1 | 3,601 | `envelope` |

Each replay confirms position 110 and the gate opening at tick 3,530. The process interruption is at the boundary between staging and publication. Truncation is injected into the disposable test store. Power loss, a physical full disk, and capture from a runtime trap still need verification.

## Capture a Gate goal timeout

Opt in with `scenario run gate --crash-store DIR` to save the final inputs when the Gate scenario finishes without meeting its goal. The command keeps exit status 1 and the ordinary `goal_timeout` diagnostic. Its `crash_capture` field gives the committed generation or the storage error. Successful scenarios, invalid fixtures and runs without the flag do not write a crash capture.

The report derives the checkpoint and at most 120 inputs from the ordinary scenario tape. Only the typed Gate state and logical inputs go into the local store. Reopen the report via `crash-window recover` in a fresh process. This path handles a normal failed goal. Unexpected runtime traps and general event history remain open.

```sh
mkdir -p out
dir=$(mktemp -d out/gate-timeout.XXXXXX)
mkdir "$dir/fixtures"
printf '%s\n' '{"scene":"gate","seed":7,"goal":"open","steps":[{"ticks":140,"input":{}}]}' > "$dir/fixtures/gate.json"
blood build rakt.headless -o rakt
(
    cd "$dir"
    ../../rakt scenario run gate --crash-store saved
    printf 'scenario exit=%s\n' "$?"
    ../../rakt crash-window recover saved
    ../../rakt scenario run gate --crash-store fixtures/gate.json
    printf 'scenario with write refusal exit=%s\n' "$?"
)
```

The idle fixture misses the open-gate goal at tick 140. The baseline returned exit 1 and created no store. With capture enabled it still returns exit 1, commits generation 1 and replays 120 inputs from checkpoint 20 to tick 140 at position 32. Supplying the fixture file as the destination refuses the write while preserving the goal diagnostic and exit 1.
