# Register a typed extension

The [extension kit](../engine/extensions.blood) supports optional gameplay, editor and asset-import callbacks compiled into a trusted Blood application. The engine owns the registered state and tracks generation changes. The game supplies behavior and data. Reload replaces a live instance with another revision available in the application. No dynamic library or source is loaded at runtime.

## Run the independent package

Use Git and Blood 0.0.19 at this revision. From the repository root run `blood run rakt.bench` or export a standalone workspace.

```sh
set -e
stage=$(mktemp -d)
git archive HEAD examples/consumer | tar -xf - -C "$stage"
root="$stage/examples/consumer"
git archive HEAD LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal | tar -xf - -C "$root/kit"
cd "$root"
blood check
blood run extension_host.main
```

[Waymarks](../examples/consumer/waymarks/marks.blood) is a component package with public entry points for creating, using and releasing its own marker data. A [separate host](../examples/consumer/extension_host/main.blood) depends on both Waymarks and the exported Rakt kit. It uses no private engine files, game code from the repository root or graphics device.

| Observation | Expected result |
| --- | --- |
| API 1.1 | A module targeting 1.0 loads. A different major or newer minor fails before calling its initializer. |
| Marker at input 6 | Revision 1 returns 10. Failed revision 2 leaves 10 available. Successful revision 2 returns 15 and opens editor preview. |
| Bad requests | Ten refusals include a duplicate, an undeclared operation, rejected upgrades, stale handles and a request after shutdown. |
| Five initialization attempts | Four succeed. One fails without publishing its candidate. Peak active entries are two. |
| Four cleanup receipts | Revisions 1, 2, 2 and 1. Shutdown runs twice and leaves zero active entries. |

The process emits one JSON record and returns 0 on success. The [benchmark](../bench/extension_kit.blood) checks the scalar counts and the ordered errors, responses and cleanup receipts independently.

## Host contract

1. Create `registry<T>(owner,grants,capacity)` with a stable nonzero owner ID and 1–64 entries. Use a distinct owner ID for each registry lifetime that could share handles. The host chooses its state type and can use a tagged enum for unrelated components.
2. Give `register` a `Module` with nonzero ID, revision and required features. `compatible` checks API versions and host grants without allocating state. Gameplay, editor and import access are independent. An undeclared operation is denied even when the host grants it to another component.
3. The factory returns owned state or `None`. It must release any temporary allocations on failure. `dispatch` validates the generation and feature before passing mutable state and a typed event to the handler. A handler returns a game-defined integer response. Keep external resources private to the state.
4. Give `reload` the existing handle, a strictly newer revision of the same ID, a factory and a cleanup callback. Both versions may be live briefly during initialization. A failed candidate leaves the old handle usable. On success the registry cleans the old state and issues a fresh generation.
5. Use `unregister` to retire a handle. Reusing an ID never revives its previous generation. `shutdown` drains the remaining entries and closes the registry. Cleanup is infallible and runs once per successfully initialized state. Always call shutdown before dropping the host, including on early exit.

Use `counts` for the live diagnostic snapshot. `attempts` counts calls to the factory and excludes compatibility refusals. `initialized` equals `cleaned + active` at each completed operation. Entry counts bound published modules, while their private memory and any work performed in callbacks remain the host's responsibility. Capability checks gate this interface. Trusted components still run as ordinary application code.
