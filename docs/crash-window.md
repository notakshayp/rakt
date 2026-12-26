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

This slice covers a stock gate replay generated on request. Capturing after a live process trap, recording general game events, and exercising a full disk or a crash during the write are further work.
