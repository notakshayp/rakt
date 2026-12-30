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

This demo generates a stock Gate replay on request. The checks below cover interrupted publication, a goal timeout and a native Gate worker trap.

## Preserve a checkpoint across an interrupted write

Use a dedicated, trusted folder for one writer at a time. `checkpoint` validates an existing capture, stages it and publishes it through the [save store](saves.md). The store reuses a fixed pair of generations with CRC32 over the serialized payload. `recover` replays the most recent committed generation through the Gate simulation, with fallback on a damaged envelope or checksum. It reports the generation and any recovery reason. Connected Gate captures use format 1. The regular `replay` command still reads standard `.rkt` tapes.

The shared **Gate crash recovery** row uses the following commands in separate processes. Copying the committed file to the pending path reproduces the disk state after atomic publication and before cleanup. The writer probe then stages an extra input, writes a separate fixture for the second publication and exits before publishing. A second probe damages the pending envelope and confirms publication is refused.

```sh
mkdir -p out
dir=$(mktemp -d out/gate-crash.XXXXXX)
blood build rakt.headless -o rakt
blood build rakt.checks.stage_gate_crash_probe -o out/gate-crash-stage
./rakt crash-window demo "$dir/first.json"
./rakt crash-window checkpoint "$dir/first.json" "$dir/store"
cp "$dir/store/slot-1-1.json" "$dir/store/slot-1.pending"
./rakt crash-window recover "$dir/store"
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
| Published bytes remain on the pending path after cleanup is interrupted | 1 | 3,601 | — |
| Writer exits after staging | 1 | 3,601 | `interrupted` |
| Publication refuses the damaged pending file | 1 | 3,601 | `interrupted` |
| Replacement is published | 2 | 3,602 | — |
| Test truncates generation 2 | 1 | 3,601 | `envelope` |

Each replay confirms position 110 and the gate opening at tick 3,530. With Blood 0.0.19 on Linux, [a0eabb8](https://github.com/notakshayp/rakt/commit/a0eabb84327e9ce5e80db1ab79ef571b3d8f7989) reported `"recovery":"interrupted"` for the already committed bytes, while the revised reader reports `"recovery":null` and replays the same 120 inputs. The recovery command leaves the pending file intact. The writer probe exercises a separate interruption before publication. Truncation is injected into the disposable test store. Power loss and a physical full disk still need verification.

### Publish when a second payload write is refused

The **Gate crash recovery** row checks that the published file has the same filesystem identity as the validated pending file. The writer renames it within the store directory. A failed rename leaves the previous committed generation available.

On Linux with Blood 0.0.19, use the headless and staged-writer builds above. For the before result, copy only [`bench/crash_store.blood` from 1e6bf9b](https://github.com/notakshayp/rakt/blob/1e6bf9bb7f8188d739b974a4a4b939c40b05c773/bench/crash_store.blood) into [4d06510](https://github.com/notakshayp/rakt/commit/4d065107c133e3bdb11963ca51ce2e245c0deae4) before building. This probe saves generation 1, pauses generation 2 after staging, sets a zero-byte file-size limit on the paused writer and then resumes it. The limit is applied only to the writer process.

```sh
python3 - <<'PY'
import pathlib, resource, signal, subprocess, tempfile

signal.signal(signal.SIGXFSZ, signal.SIG_IGN)
with tempfile.TemporaryDirectory(dir="out") as scratch:
    directory = pathlib.Path(scratch)
    first = directory / "first.json"
    store = directory / "store"
    subprocess.run(["./rakt", "crash-window", "demo", first], check=True)
    subprocess.run(["./rakt", "crash-window", "checkpoint", first, store], check=True)
    with subprocess.Popen(
        ["./out/gate-crash-stage", store, directory / "next.json", "--publish-after-input"],
        stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
        text=True, restore_signals=False,
    ) as writer:
        assert writer.stderr.readline().strip() == "staged"
        resource.prlimit(writer.pid, resource.RLIMIT_FSIZE, (0, 0))
        report, _ = writer.communicate("p", timeout=10)
        print(writer.returncode, report.strip())
    subprocess.run(["./rakt", "crash-window", "recover", store], check=True)
PY
```

| Result under the limit | Previous writer | Current writer |
| --- | --- | --- |
| Publish exit | 3, `publish` error | 0, `same_file: true` |
| Fresh process recovers | Generation 1, tick 3,601, `interrupted` | Generation 2, tick 3,602 |
| Inputs verified | 120 | 121 |

Generation 1 stayed byte-identical in both runs. The process limit exercises a real rejected payload write. Disk exhaustion, directory metadata exhaustion and power-loss durability remain open.

### Recover past an oversized generation

An oversized regular file now counts as a damaged generation. The reader checks the 1 MiB limit before loading its contents. If the other generation passes validation, a fresh process can replay it and the next checkpoint can replace the damaged side.

With the same headless and staged-writer builds used above, run each version in a fresh directory. These commands extend only the second committed file to 1,048,577 bytes.

```sh
dir=$(mktemp -d out/gate-oversized.XXXXXX)
./rakt crash-window demo "$dir/first.json"
./rakt crash-window checkpoint "$dir/first.json" "$dir/store"
./out/gate-crash-stage "$dir/store" "$dir/next.json" --publish
./rakt crash-window recover "$dir/store"
python3 - "$dir/store/slot-1-0.json" <<'PY'
import pathlib, sys

path = pathlib.Path(sys.argv[1])
with path.open("ab") as file:
    file.write(b" " * (1048577 - path.stat().st_size))
PY
./rakt crash-window recover "$dir/store"
printf 'recovery exit=%s\n' "$?"
```

On Linux x86-64 with Blood 0.0.19, both runs initially replayed 121 inputs through tick 3,602. After the append, [423bfef](https://github.com/notakshayp/rakt/commit/423bfefb346bc445d48df9cdc464e6252c7b8f2d) exited 1 with `{"ok":false,"error":"size"}`. The revised reader exits 0 and reports:

```text
{"ok":true,"generation":1,"recovery":"size","checkpoint_tick":3481,"verified_inputs":120,"state":{"tick":3601,"x":110,"opened_at":3530}}
```

Run `./rakt crash-window checkpoint "$dir/next.json" "$dir/store"` and recover again to verify generation 2 and all 121 inputs. The shared **Gate crash recovery** row also replaces the slot with a directory and verifies that recovery reports `read` and exits 1. This test models file damage in a disposable store.

## Capture a Gate goal timeout

Opt in with `scenario run gate --crash-store DIR` to save the final inputs when the Gate scenario finishes without meeting its goal. The command keeps exit status 1 and the ordinary `goal_timeout` diagnostic. Its `crash_capture` field gives the committed generation or the storage error. Successful scenarios, invalid fixtures and runs without the flag do not write a crash capture.

The supervisor derives the checkpoint and at most 120 inputs from the logical controls acknowledged after completed Gate steps. Only the typed Gate state and logical inputs go into the local store. Reopen the report via `crash-window recover` in a fresh process. This example handles a normal failed goal. The next example exercises a native runtime trap.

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
    printf '%s\n' 'blocked tape directory' > out
    ../../rakt scenario run gate --record --crash-store recorded
    printf 'scenario with tape write refusal exit=%s\n' "$?"
    ../../rakt crash-window recover recorded
)
```

The idle fixture misses the open-gate goal at tick 140. The baseline returned exit 1 and created no store. With capture enabled it still returns exit 1, commits generation 1 and replays 120 inputs from checkpoint 20 to tick 140 at position 32. Supplying the fixture file as the destination refuses the write while preserving the goal diagnostic and exit 1.

The last commands obstruct the optional `--record` tape with a regular file called `out`. The scenario exits 3 and reports `record_error: "write_failed"` alongside `goal_timeout`. Recovery independently replays the same 120 inputs through tick 140 from `recorded`. A successful Gate run with the same tape obstruction reports `record_write_failed` and creates no crash capture.

### Replay the disconnected plate

The stock `broken` scenario walks to the plate with its trigger disconnected.
It ends at position 108 after 40 ticks with the gate still closed.

```sh
mkdir -p out
dir=$(mktemp -d out/broken-gate.XXXXXX)
blood build rakt.headless -o rakt
./rakt scenario run broken --crash-store "$dir/store"
printf 'scenario exit=%s\n' "$?"
./rakt crash-window recover "$dir/store"
```

The previous engine rejected the flag with exit 2 and created no store.
[Baseline db061ed](https://github.com/notakshayp/rakt/commit/db061ede7cab350ebd7bbb0d7931c9883440c56f)

The scenario now exits 1 with the original `goal_timeout` and a committed
generation. A fresh Linux x86-64 recovery process reports the checkpoint,
40 verified inputs and the closed gate.

```text
{"ok":true,"generation":1,"recovery":null,"checkpoint_tick":0,"verified_inputs":40,"state":{"tick":40,"x":108,"opened_at":0}}
```

The shared Gate timeout check repeats this route. Its window uses format 2
to select the disconnected plate. Format 1 still uses the connected plate.

## Capture a Gate runtime trap

The same `scenario run gate --crash-store DIR` command runs an opt-in Gate scenario in a separate process. Each completed step sends one byte containing the five logical input flags. The parent can reconstruct a bounded 120-input window even when the worker traps. The normal worker exit and goal-timeout diagnostic are preserved. If the worker exits with the Blood runtime trap code 101, the parent saves only the completed prefix and itself exits 101. The compiler's original diagnostic goes to stderr. Its text is never stored.

The **Gate trap capture** check runs a separate native Blood fixture. It walks right for 40 ticks, back for 20 and idles through tick 140, then triggers a real bounds trap before processing the next input. To repeat that check:

```sh
mkdir -p out
dir=$(mktemp -d out/gate-trap.XXXXXX)
blood build rakt.headless -o rakt
blood build rakt.checks.gate_trap_probe -o out/gate-trap-probe
./out/gate-trap-probe --worker > "$dir/receipts"
printf 'worker exit=%s\n' "$?"
test ! -e "$dir/store"
./out/gate-trap-probe "$dir/store"
printf 'supervised exit=%s\n' "$?"
./rakt crash-window recover "$dir/store"
```

Both processes print a bounds-check diagnostic to stderr and exit 101. The worker alone writes no capture. The parent publishes generation 1. Passing an existing regular file as the destination preserves exit 101 and reports the publication error. A fresh recovery process reports:

```text
{"ok":true,"generation":1,"recovery":null,"checkpoint_tick":20,"verified_inputs":120,"state":{"tick":140,"x":72,"opened_at":30}}
```

### Capture a Gate worker abort

Run the same fixture with `--abort` to raise SIGABRT after tick 140. The supervisor reports the signal and returns exit 134. It saves the validated input prefix even if the abort interrupts the final diagnostic. The fixture disables core files for this run.

```sh
dir=$(mktemp -d out/gate-abort.XXXXXX)
status=0
./out/gate-trap-probe "$dir/store" --abort || status=$?
printf 'supervisor exit=%s\n' "$status"
./rakt crash-window recover "$dir/store"
```

With the same fixture built against main `58fb096`, the child died from SIGABRT after sending 140 receipts. The supervisor returned exit 3 with `gate_worker_io`, and recovery returned `empty`. The current implementation produces the following output on Linux x86-64 with Blood 0.0.19.

```text
{"ok":false,"error":"worker_abort","worker_signal":6,"tick":140,"crash_capture":{"ok":true,"generation":1}}
supervisor exit=134
{"ok":true,"generation":1,"recovery":null,"checkpoint_tick":20,"verified_inputs":120,"state":{"tick":140,"x":72,"opened_at":30}}
```

### Capture a Gate worker segmentation signal

For [#219](https://github.com/notakshayp/rakt/issues/219), the same native fixture can raise SIGSEGV after the 140th receipt. This exercises the worker's actual process status without causing an invalid memory access. Core files are disabled for the fixture. Use the builds from the runtime trap example.

```sh
dir=$(mktemp -d out/gate-segv.XXXXXX)
status=0
./out/gate-trap-probe "$dir/store" --segv || status=$?
printf 'supervised exit=%s\n' "$status"
./rakt crash-window recover "$dir/store"
```

With the same fixture built against [c6b264c](https://github.com/notakshayp/rakt/commit/c6b264c42c7f898f48c92f3fdd7ca419f4461ee8), the supervisor returned exit 3 and `gate_worker_io`. Recovery returned `empty`. The current build produced the following on Linux x86-64 with Blood 0.0.19.

```text
{"ok":false,"error":"worker_segfault","worker_signal":11,"tick":140,"crash_capture":{"ok":true,"generation":1}}
supervised exit=139
{"ok":true,"generation":1,"recovery":null,"checkpoint_tick":20,"verified_inputs":120,"state":{"tick":140,"x":72,"opened_at":30}}
```

The supervisor recognizes the operating-system signal. A normal child exit with code 139 cannot publish a capture. As with the abort case, the save contains the typed replay window, with no worker stderr or stack addresses.

### Capture a Gate worker arithmetic signal

For [#219](https://github.com/notakshayp/rakt/issues/219), raise SIGFPE in the same native worker after its 140th completed input. The fixture disables core files and raises the operating-system signal directly. It does not perform an invalid arithmetic operation.

```sh
mkdir -p out
dir=$(mktemp -d out/gate-fpe.XXXXXX)
blood build rakt.headless --release -o rakt
blood build rakt.checks.gate_trap_probe --release -o out/gate-trap-probe
status=0
./out/gate-trap-probe "$dir/store" --fpe || status=$?
printf 'supervisor exit=%s\n' "$status"
./rakt crash-window recover "$dir/store"

status=0
./out/gate-trap-probe "$dir/ordinary" --exit-136 || status=$?
printf 'ordinary supervisor exit=%s\n' "$status"
test ! -e "$dir/ordinary"
```

Copy only [`bench/crash_store.blood` from 09ce91e](https://github.com/notakshayp/rakt/blob/09ce91e672a14562fb655f2bc343feb06bae624c/bench/crash_store.blood) into a checkout of [6ef8f30](https://github.com/notakshayp/rakt/commit/6ef8f30f3ef6ed391bf78a670bb1b4eaf23baeb0) to run the same fixture against the earlier supervisor. On Linux x86-64 with Blood 0.0.19, it returned `gate_worker_io` with exit 3 and recovery returned `empty`. The revised native path produces:

```text
{"ok":false,"error":"worker_arithmetic_fault","worker_signal":8,"tick":140,"crash_capture":{"ok":true,"generation":1}}
supervisor exit=136
{"ok":true,"generation":1,"recovery":null,"checkpoint_tick":20,"verified_inputs":120,"state":{"tick":140,"x":72,"opened_at":30}}
{"ok":false,"error":"gate_worker_io"}
ordinary supervisor exit=3
```

The ordinary-exit control sends the same inputs and returns code 136 without a signal. It leaves the store empty. The save contains logical inputs and the typed checkpoint. Worker diagnostics still go only to stderr.

### Capture a Gate worker bus signal

For [#219](https://github.com/notakshayp/rakt/issues/219), the native probe raises SIGBUS after completing the same 140 Gate steps. This checks the operating-system exit status and replay after the signal.

```sh
mkdir -p out
dir=$(mktemp -d out/gate-bus.XXXXXX)
blood build rakt.headless --release -o rakt
blood build rakt.checks.gate_trap_probe --release -o out/gate-trap-probe
status=0
./out/gate-trap-probe "$dir/store" --bus || status=$?
printf 'supervisor exit=%s\n' "$status"
./rakt crash-window recover "$dir/store"

status=0
./out/gate-trap-probe "$dir/ordinary" --exit-bus || status=$?
printf 'ordinary supervisor exit=%s\n' "$status"
test ! -e "$dir/ordinary"
```

Copy only [`bench/crash_store.blood` from 1e24539](https://github.com/notakshayp/rakt/blob/1e24539fb4fd0b4764df579ced9095a5ddb34d4c/bench/crash_store.blood) into [255f7bf](https://github.com/notakshayp/rakt/commit/255f7bf4751ef60363595083350da2fa737bd232) to run the same probe on the baseline supervisor. On Linux x86-64 with Blood 0.0.19, the baseline returned exit 3 with `gate_worker_io` and recovery returned `empty`. The revised Linux run produced:

```text
{"ok":false,"error":"worker_bus_error","worker_signal":7,"tick":140,"crash_capture":{"ok":true,"generation":1}}
supervisor exit=135
{"ok":true,"generation":1,"recovery":null,"checkpoint_tick":20,"verified_inputs":120,"state":{"tick":140,"x":72,"opened_at":30}}
{"ok":false,"error":"gate_worker_io"}
ordinary supervisor exit=3
```

On macOS the probe expects SIGBUS 10 and supervisor exit 138. The ordinary worker exit with the corresponding numeric code leaves the store empty on either platform. Recovery uses the same typed Gate checkpoint and input window as the other signal controls.

### Capture a Gate worker watchdog expiry

For [#219](https://github.com/notakshayp/rakt/issues/219), run the same fixture with `--watchdog`. The worker sends 140 completed receipts, then waits past the production supervisor's ten-second deadline. Copy only the updated `bench/crash_store.blood` into a checkout of [c60e58f](https://github.com/notakshayp/rakt/commit/c60e58f11f320643640ba5f6904905cb8a10e0aa) and use the same builds to reproduce the baseline.

```sh
dir=$(mktemp -d out/gate-watchdog.XXXXXX)
status=0
./out/gate-trap-probe "$dir/store" --watchdog || status=$?
printf 'supervised exit=%s\n' "$status"
./rakt crash-window recover "$dir/store"
```

On Linux x86-64 with Blood 0.0.19, the baseline returned `gate_worker_io` with exit 3 and recovery returned `empty`. The current build preserves exit 3 and the bounded receipt window.

```text
{"ok":false,"error":"worker_timeout","tick":140,"crash_capture":{"ok":true,"generation":1}}
supervised exit=3
{"ok":true,"generation":1,"recovery":null,"checkpoint_tick":20,"verified_inputs":120,"state":{"tick":140,"x":72,"opened_at":30}}
```

The supervisor reads the receipt pipe during the run. Reads and reaping share the original deadline. The supervisor stops the worker before it publishes a capture from the validated prefix. The protocol still rejects truncated, malformed and oversized receipt data. The local store contains only the typed Gate replay window.

The `--terminate` control sends SIGTERM after the same route. It returns exit 3 with `gate_worker_io` and leaves the store empty. The shared Gate trap capture check covers the bounds trap, abort, arithmetic, bus, illegal-instruction and segmentation signals, watchdog and ordinary exits. Live games, other exit causes, general event logs and physical disk failures still need verification. A worker that stops before the first completed step has no replay to save.

### Capture a Gate worker illegal-instruction signal

For [#219](https://github.com/notakshayp/rakt/issues/219), the native probe sends itself SIGILL after 140 completed Gate steps. It does this without executing an illegal instruction and disables core files. The companion worker returns the same number through ordinary process exit.

Both workers use the scenario supervisor's bounded pipe and ten-second deadline. Before classifying the result, the probe requires the operating system to report signal 4 for `--illegal` and ordinary exit 132 for `--exit-illegal`. Each must send exactly the 12-byte header `rakt-gate-1\n` and 140 input bytes in order (40 right, 20 left, 80 idle). An early worker error or a short route fails the probe even if the supervisor would have returned exit 3 with no store.

On macOS, [the release check](https://github.com/notakshayp/rakt/actions/runs/52739237324/job/163228076652) printed a SIGILL backtrace, returned `gate_worker_io` and left no replay. Darwin can re-enter [Blood's signal handler](https://github.com/anomalyco/blood/blob/v0.0.19/compiler/llvm/llvm_crash_unwind.blood#L401-L459) and produce an ordinary exit 132. Gate cannot infer a crash from that exit code.

The supervisor launches the macOS worker directly with a one-entry environment, `BLOOD_BACKTRACE=0`. The fixed Gate worker reads its fixtures from the working directory and takes its settings from arguments. It does not inherit other environment variables on macOS. This trades the worker's native backtrace for the original signal status. The parent keeps its settings. Run the commands below with `BLOOD_BACKTRACE=1` in the parent to check that a real SIGILL still creates a replay and an ordinary exit 132 leaves no store.

```sh
set -eu
mkdir -p out
dir=$(mktemp -d out/gate.XXXXXX)
blood build rakt.headless --release -o rakt
blood build rakt.checks.gate_trap_probe --release -o "out/gate probe=trap"
status=0
BLOOD_BACKTRACE=1 "out/gate probe=trap" "$dir/store" --illegal || status=$?
test "$status" = 132
./rakt crash-window recover "$dir/store"
status=0
BLOOD_BACKTRACE=1 "out/gate probe=trap" "$dir/control" --exit-illegal || status=$?
test "$status" = 3
test ! -e "$dir/control"
```

Copy just [`bench/crash_store.blood` from 3f0d08a](https://github.com/notakshayp/rakt/blob/3f0d08abbe7fcc17ad7e3fc856219522e1873faa/bench/crash_store.blood) into [19edc4b](https://github.com/notakshayp/rakt/commit/19edc4b968a34e0df3023bdf848f5ae5d762c48c) and build it for the before result. The old Linux supervisor returned `gate_worker_io` and exit 3. A fresh recovery process reported `empty`. The revised supervisor returned exit 132 and preserved the validated prefix:

```text
{"ok":false,"error":"worker_illegal_instruction","worker_signal":4,"tick":140,"crash_capture":{"ok":true,"generation":1}}
{"ok":true,"generation":1,"recovery":null,"checkpoint_tick":20,"verified_inputs":120,"state":{"tick":140,"x":72,"opened_at":30}}
```

Use the pinned fixture for the historical comparison. The current fixture depends on the shared worker launcher, which the old supervisor lacks.

An ordinary worker exit 132 still returns `gate_worker_io` with supervisor exit 3 and leaves no store. This is the Gate fixture. General live-game capture and physical storage failures remain open.
