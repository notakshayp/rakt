# Generate and test a standalone game

[Project API](../engine/projects.blood) · [Runtime probes](../engine/project_probe.blood) · [Buoy template](../examples/consumer/starter/play.blood) · [Game-owned generator](../examples/consumer/yard/project.blood)

Buoy moves a marker using recorded commands and one launch input. The console release runs with CPU graphics. The Apple Silicon application also draws a triangle with Metal and checks the readback. A file probe validates an existing recording without playing it. Neither route requires the repository, an agent server or a network connection after packaging.

## Clean project

Use [Blood 0.0.19](platforms.md) and a committed checkout. The following export copies the reviewed SDK subset and the game's authored source files. The generator writes the workspace and package metadata, lock, assets and release directory. The project name in the game source is `buoy`.

```sh
set -e
rev=$(git rev-parse --verify HEAD)
stage=$(mktemp -d)
git archive "$rev" examples/consumer | tar -xf - -C "$stage"
root="$stage/examples/consumer"
git archive "$rev" LICENSE engine platform/cocoa.blood platform/device.blood platform/window.blood platform/scene.blood platform/scene.metal | tar -xf - -C "$root/kit"
git show "$rev":docs/evidence/ember.wav > "$root/starter/ember.wav"
cd "$root"
blood build yard.scaffold -o buoy-maker
./buoy-maker north "$rev" console
./buoy-maker north "$rev" verify
./buoy-maker south "$rev" console
cp -R north/release north-play
cp -R south/release south-play
(cd north-play && ./buoy right)
(cd south-play && ./buoy right && ./buoy left)
```

The two right-input runs must agree on both hashes and the state sequence `[2,3,2,4,3,4,2,3]`. Left input must give `[0,1,0,2,1,2,0,1]`. Each run verifies all listed resource bytes before use, checks 2,048 CPU pixels, scans 70,000 frames of 24 kHz mono PCM for a nonzero signal and round-trips the recorded state through an atomic file. Use a writable directory for this sample. It declines to overwrite a previous probe file. The console reads resources from its working directory.

## SDK and release contract

- `rakt.projects.generate` takes a new destination, the exported kit, a trusted flat game template directory and a `Spec`. Use a lowercase game identifier, the full checked-out Git revision, authored Blood file names including `main.blood`, `Info.plist` in the template, and explicit asset names. Source files are copied intact. No project-supplied command is executed.
- Keep the returned `Pin` as the reference. `sdk.lock.json` records the Blood toolchain, selected revision, sorted SDK content fingerprint, source fingerprint and asset manifest digest. The generated workspace pins the toolchain and its game depends only on the local exported SDK. `pinned` checks the expected lock, SDK inventory, generated package, authored game and assets before release. The generator records the revision provided by the caller. The archive commands tie those bytes to the chosen checkout. Digests detect drift relative to a trusted reference and provide no publisher identity.
- The flat `assets.json` records each game's file name, byte length and BLAKE3 digest. `verify_assets` checks the manifest identity and each asset with bounded reads. Individual files are limited to 32 MiB and each input set to 128 MiB. New resource and source lists are limited to 128 names each. Symlinks and subdirectories are outside the exported SDK layout.
- `release` checks the generated workspace with `blood check`, then invokes `blood build` with `--release` for the fixed `headless` or `main` entry. The distribution contains the executable, license, lock, resource index and only the declared assets. The app adds its property list. A release destination must be new. Keep generated workspaces, local saves and diagnostic reports separate from the distribution.
- `bundle_bytes` sums regular file lengths. The portable check records both package sizes, each game's `start_ns` from entry to the first validated state, and `process_ns` from starting the first executable through its exit. Binaries can differ across toolchains or build directories. The reproducibility checks compare the SDK, authored source, asset and replay fingerprints.

## Apple Silicon signing and launch

After the clean export, use a graphical Apple Silicon Mac with the command-line tools. This creates a locally signed test application. Launching it runs the sample once and writes `probe.json` beside the app.

```sh
./buoy-maker harbor "$rev" mac
cd harbor/release
codesign --force --sign - buoy.app
codesign --verify --strict buoy.app
open -n -W buoy.app
cat probe.json
```

Expect the same right-input replay and asset hashes and 512 cyan Metal pixels. The shared suite's signed launch adds an explicit right-input fixture before signing. Its reported app size includes that fixture and the signature. Portable mode can compile the app on Apple Silicon and leaves its graphical launch unmeasured.

For external distribution use a release machine with a configured Developer ID Application identity. Sign the completed app with hardened runtime and a secure timestamp. Verify the signature, create the distribution archive, submit it with `xcrun notarytool` using a preconfigured Keychain profile, then staple and validate the ticket before distributing the finished app. See Apple's [notarization workflow](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow) and [notarytool guide](https://developer.apple.com/documentation/technotes/tn3147-migrating-to-the-latest-notarization-tool). The game, generator and tests accept no signing credentials and perform no submission. Production signing and notarization are outside the sample's verification.

## Read the capability report

Run `blood run rakt.bench` on a committed checkout. Add `-- --metal` for the native graphical launch. The suite also introduces a new SDK file and corrupts an isolated runtime command file. Both must be rejected. Read the `platforms` rows of **Standalone release** and **Standalone Apple Silicon** in the JSON report. Only observed launches receive a launched status.

| Target | Probe coverage or blocker |
| --- | --- |
| Linux x86-64 headless | Native CLI input, recorded controls, software rasterization, PCM validation and local storage |
| Linux desktop | No desktop windowing or input adapter |
| Apple Silicon macOS | App launch, recorded controls, CPU and Metal readbacks, PCM validation and local storage when requested |
| Windows | No validated launcher or native backend |
| Web | No browser runtime or deployment adapter |
| iOS | No mobile lifecycle, input and distribution adapter |
| Android | No mobile lifecycle, input and distribution adapter |

This test cannot establish physical keyboard, gamepad or speaker operation, display timing or mobile support. Consult the [host record](platforms.md) for earlier device-specific checks.

### Paired release probes

The [Linux x86-64 run](https://github.com/notakshayp/rakt/actions/runs/51530334886/job/159254894554) built the headless sample twice at 476,551 B. Measured entry time was 515,363 ns and process time was 1,073,774 ns. Reversing the first input changed the replay as expected.

The [combined desktop export](https://github.com/notakshayp/rakt/commit/f440e952a0d5e65a1ec993c77e005bb6d465d23e) ran the same standalone generator, probe, starter and harness with Blood 0.0.19 on an Apple M5. Two clean CLI builds measured 493,561 B each, with 3,308,750 ns to entry and 358,040,542 ns for the process. The ad hoc signed app measured 546,219 B and reported 323,949,500 ns at startup. The [native report](evidence/buoy-m5.json) records the revision, SDK lock and eight replay states. It covered 2,048 software pixels and 512 Metal pixels, checked 70,000 PCM frames at 24 kHz and round-tripped 17 B of storage.

The recorded-input replay and asset digests agreed across Linux, macOS CLI and the signed app. Dependency locks include the SDK revision and can differ. These are individual startup observations. Signing here supports local testing only.
