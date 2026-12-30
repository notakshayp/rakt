# Blood compiler objects in CI

Each successful part of the suite on main saves its own native object cache
per runner image and compiler archive. The newest one is restored, so it
follows the code. A new image, toolchain or platform gets a cold start.
Pull requests restore the cache of part 1, which runs the engine tests.
Only main saves. Release runs and same-repository pull
requests can restore. Fork PRs never use this step.

The path is a dedicated `BLOOD_OBJ_CACHE` outside the checkout. It includes
Blood's object files and their compiler receipts. Blood 0.0.19 decides
which objects match the code being compiled. No workspace store, test
verdict, benchmark report or application is restored. All commands in the
[verification matrix](benchmarks.md#when-each-suite-runs) still run.
A missing image identifier or cache entry leaves the build cold.
The runner sets aside any partially restored directory before compilation.
To retire a cache generation, bump the key prefix in the
[shared action](../.github/actions/blood/action.yml).

## Reproduce the consumer measurement

From a trusted checkout use Bash, Git, tar and Blood 0.0.19. This makes two
clean SDK exports. They share only the object directory. Check both test
summaries and compare `emit_receipt` counts and wall times in the logs.

```bash
set -eo pipefail
d=$(mktemp -d)
for variant in cold warm; do
  mkdir "$d/$variant" "$d/home-$variant"
  git archive HEAD engine LICENSE examples/consumer platform | tar -xf - -C "$d/$variant"
  (
    cd "$d/$variant/examples/consumer"
    cp -R ../../LICENSE ../../engine kit/
    mkdir -p kit/platform
    cp ../../platform/{cocoa.blood,device.blood,window.blood,scene.blood,scene.metal} kit/platform/
    unset BLOOD_DB BLOOD_PKG_CACHE
    export XDG_CACHE_HOME="$d/home-$variant/.cache"
    export HOME="$d/home-$variant" BLOOD_OBJ_CACHE="$d/obj"
    export BLOOD_TEST_PROFILE=1 BLOOD_NO_VERDICT_CACHE=1
    { time blood check >"$d/$variant-check.log" 2>&1; } 2>"$d/$variant-check.time"
    { time blood test >"$d/$variant-test.log" 2>&1; } 2>"$d/$variant-test.time"
    tail -n 1 "$d/$variant-test.log"
    cat "$d/$variant-"*.time
  )
done
echo "Logs in $d"
```

A Linux x86-64 measurement on `4f4126b` executed 1,105 tests per export
with no failures or skips. Check plus test took 55.95 seconds cold and
46.02 seconds warm. The warm test profile recorded 878 hits and zero
new object compilations. This pair measures the local compiler only.
Use the complete Actions job duration, including transfer, for hosted
comparisons. Record time waiting for a runner separately.
