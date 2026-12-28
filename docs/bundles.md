# Audit and patch release data

[Dependency walk](../engine/bundles.blood) · [Installer](../engine/bundle_install.blood) · [Yard build](../examples/consumer/yard/release.blood) · [Offline client](../examples/consumer/yard/install.blood)

The [asset bank](assets.md) prepares a single skinned banner. The game supplies launch scenes, dynamic requests and optional content to `rakt.bundles`. Each emitted package contains a versioned manifest and independently compressed payloads. The same bytes feed an Apple Silicon Metal client and a portable CPU client.

## Apple Silicon

On a graphical Apple Silicon Mac run `blood run rakt.bench -- --metal` from a committed revision with Blood 0.0.19. Use `blood run rakt.bench -- --desktop` when applications require a manual launch from Finder. **Release on Metal** builds and locally signs the Depot check application. The [native route](../examples/consumer/depot/main.blood) reads the actual installed Metal source, packed texture and mesh, uploads their data and verifies four offscreen readbacks. With the banner centred, the middle pixel must be red for the core install and green for the patched install. The move-right input must shift the banner away from that pixel. Separate input times cover opening the installation, shader and renderer setup, upload, command handling and two completed readbacks. A skipped Metal row provides no hardware evidence.

## Portable contract

1. Supply `Input` rows with stable positive IDs and explicit provenance. Pass only intended game assets as `.Runtime`. Captures, tests and developer transports are excluded by type. A runtime reference to an excluded row fails. The engine never scans a directory to discover files to ship.
2. Sort rows and reference lists by ID and roots by role then ID. `build` accepts 512 rows, 128 roots, 128 references per row, 16 MiB per reachable input and 64 MiB of reachable source bytes, counting aliases. Declare a launch root and enumerate any dynamically named content. Dynamic dependencies cannot be inferred from game code.
3. Read the returned audit and manifest. Each entry carries its logical ID, immediate parent, first root, dependencies, group, uncompressed input size and digest, compressed size and digest and canonical payload owner. Repeated content stores a single chunk. Shared dependencies move into core. The audit includes unreachable runtime IDs and excluded developer IDs. Audit output stays outside release data.
4. Use `full` to emit an initial package into a fresh directory. Use `patch` with a previous manifest and its fingerprint as the new manifest's base. Supply a strictly greater generation. The patch contains its entire target manifest plus new compressed payloads, including any promoted from a non-core group into core. IDs survive edits and only changed bytes require new content addresses. Version 1 uses independent level-9 zlib streams.
5. Transfer the manifest digest through a trusted release channel. Use `stage(folder,source,digest,core,limit)` with a single writer. Set `core` for an installation that downloads only essential assets. A patch must match the current installation mode and base. The limit caps newly copied chunks per invocation. Repeating the call rechecks cached data, including any completed writes from an interrupted attempt. Staging leaves the active pointer untouched.
6. `activate` validates the complete selected set, then atomically writes one active pointer with the prior digest as backup. `open` pins an immutable manifest. `read` resolves logical IDs and verifies both digests and the exact expansion length. `rollback` validates and swaps the two generations. Keep old content while any reader may still use it.

| Root | Group | Yard example |
| --- | --- | --- |
| Launch | 0, core | Scene 1, shader 2 and model 8 with rig, animation, surface, mesh and texture |
| Dynamic | 0, core | Input binding 9 |
| Extra | 1, optional | Two references to the same recorded PCM data |
| Locale | 2 | English label |
| Cinematic | 3 | Camera track |

The file digest detects changed content relative to an expected identity. This local demonstration uses a plan file as its trusted input. A production distributor must authenticate that identity and control the destination directory. The release API concerns game data. Code signing, executable distribution and credential storage remain platform responsibilities. The installer preserves caches and offers one rollback slot. It does not garbage-collect unreachable chunks or guarantee persistence during power loss.

## Reproduce the interrupted installation

Run `blood run rakt.bench` on a committed revision or isolate the three portable processes with these commands.

```sh
set -e
stage=$(mktemp -d)
git archive HEAD examples/consumer | tar -xf - -C "$stage"
root="$stage/examples/consumer"
git archive HEAD LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal | tar -xf - -C "$root/kit"
git show HEAD:docs/evidence/ember.wav > "$root/ember.wav"
cd "$root"
blood build yard.bundle_build -o bundle-maker
blood build yard.bundle_resume -o bundle-resume
blood build yard.bundle_input -o bundle-input
./bundle-maker
mkdir offline
cp -R playable installed offline-patch release-plan.json bundle-resume bundle-input offline/
cd offline
./bundle-resume
./bundle-input
```

The builder imports and cooks twice. Both manifests and every chunk digest must agree. The graph contains 13 reachable records and 12 unique chunks. Row 11 aliases recording 10, row 14 is orphaned and rows 15–17 are excluded. Requests for a missing row and a forbidden transport fail. The texture edit changes exactly IDs 6, 7 and 8, the color sheet, material and model binding.

The first process exits after staging one of those three chunks. A fresh process receives only the two installations, patch, release identity and client programs. It checks that premature activation and a patch missing its payloads fail. It resumes with two copied and ten reused chunks. The sampled colors must be red after interruption and after failed validation, green after installation, red after rollback and green after switching back. An already-open reader retains the old red version. The third process loads the core game, handles the move-right input and checks both versions with the software rasterizer.

The report gives data download bytes including the manifest, the exact patch payload and total patch transfer, and file lengths for the active and rollback sets including their pointer. Installed sizes exclude filesystem block rounding, any older cache entries and the executable. Source bytes refer to the distribution inputs produced by the asset bank. Peak RSS is recorded separately for the installer and the fresh input process. `input_ns` measures from entry into the game through the first verified response, excluding OS process launch. `resume_ns` includes revalidation, remaining chunk writes and activation.

## Check just the Metal consumer

After the three-process test above, the shell is in the offline directory. On a graphical Mac, build and sign the native test harness from the parent package and inspect its result.

```sh
cd ..
mkdir -p Depot.app/Contents/MacOS
cp depot/Info.plist Depot.app/Contents/
blood build depot.main -o Depot.app/Contents/MacOS/depot
codesign --force --sign - Depot.app
codesign --verify --strict Depot.app
open -n -W Depot.app
cat offline/metal.json
```

Expect `ok` to be true and both `input_ns` and `patched_ns` to be positive. The native process loads its shader from release record 2.

### Apple M5 install

The [combined desktop run](https://github.com/notakshayp/rakt/commit/f440e952a0d5e65a1ec993c77e005bb6d465d23e) used Blood 0.0.19 on Darwin arm64 and the same bundle reader and Depot game. The core and full downloads were 4,324 and 94,689 B. Three changes totalled 320 payload bytes in a 3,697 B patch. The active and rollback sets measured 94,920 and 98,555 B. Install and play peak RSS reached 7,700,480 and 7,454,720 B. The command-driven input check took 1.405 ms.

The signed Depot app verified the original red square, patched green square and the rightward move in both versions. All four Metal readbacks passed. [Initial timings](evidence/depot-m5.json) cover opening the installed files, decoding assets, initializing Metal, compiling the program, uploading and checking two views. The first interval took **21.691 s**, followed by **3.835 ms** in the patched installation. The first interval is a serious startup outlier. This single ordered pair does not isolate patch cost or show that the texture change made loading faster.

### Repeating the Depot startup trial

For [#179](https://github.com/notakshayp/rakt/issues/179), run `blood run rakt.bench -- --depot` from a clean committed checkout with Blood 0.0.19 on a graphical Apple Silicon Mac. Keep other benchmarks idle. After the CPU release checks, the runner signs and launches Depot in 20 fresh processes, one at a time. Odd launches start with the original install and even launches start with the patch. Both versions must pass both pixel checks on every launch. The ordinary `--metal` and `--desktop` suites still run Depot once, original first.

Find **Release on Metal** in `out/benchmarks/report.json`. Its `data.rows` hold the trial number, order, and original and patched timings. The runner signs each launch with its expected position from 1 through 20. A receipt with a missing or wrong position fails before the summary is calculated, even if its order and timings are otherwise valid. Each total runs from opening the install through the second readback and pixel check. The six stages cover file reads, asset decoding, renderer setup, upload, first readback and moved readback. The nested setup times cover device, queue, shader library, pipeline and depth state. Setup also includes Cocoa pool creation and shader identification. These are elapsed CPU nanoseconds including waits. They exclude process launch and teardown.

The four groups in `data.summary` each contain ten totals. Cold means first in a new process and warm means second with a new renderer in that process. OS and driver caches remain untouched. At ten samples nearest-rank p95 equals the worst time. The repeated trial still needs a named Mac run. The cause of the earlier delay remains open.

The portable check reuses the receipt from trial 1 in position 3. Both positions are original-first. With just the test fixture copied onto the baseline, the assertion fails because the summarizer accepts all 20 rows. The fixed summarizer rejects the reused receipt and still accepts a complete series. The ordinary single-launch receipt has the same fields as before.

```sh
blood test --engine native --release -k 'Depot rejects a receipt reused'
```

The portable fixture checks the receipt positions. It supplies no device timings.
