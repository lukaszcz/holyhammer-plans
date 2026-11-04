# Prover and translation foundation

The historical develop-based port at `05985555e` exposes independent support.
The separate current-main integration candidate also contains `hhSchedule`,
selection and learning interfaces; the port description below does not imply
those components are absent from the integration.

- `hhConfig`: validated prover/translation runtime options and executable
  discovery (runtime settings, config files, environment, installation/PATH).
  Current main also contains learning configuration and service interfaces.
- `hhProver`: registry, command builders, recorded-output parsers, synchronous
  and cancellable asynchronous process-group runner. Registry slice tables are
  available for subsequent scheduling integration in the historical port.
- `hhTptpProblem`, `hhTypeEnc`, `hhLamTrans`, `hhMonomorph`, `hhProblemGen`:
  FOF/TFF/THF printing and problem generation, explicit type/lambda options,
  bounded monomorphization and invocation-owned export memoization.
- The develop snapshot has `hhTranslate`, `hhExport*`, `hhTptp`, and old prover
  scripts. Current main retains `hhTranslate` and `hhExport*`; it no longer
  contains the develop `hhTptp` module.

From the root of a configured checkout, the kernel and library regression
sequence includes the HolyHammer selftest:

```sh
TASK05_ROOT=$(pwd -P)
TASK05_TMP=$(mktemp -d)
mkdir -p "$TASK05_TMP/home" "$TASK05_TMP/state" "$TASK05_TMP/scratch"
env -i PATH=/usr/local/bin:/usr/bin:/bin LC_ALL=C TZ=UTC \
  HOME="$TASK05_TMP/home" HOLDIR="$TASK05_ROOT" \
  HOL4_HAMMER_DIR="$TASK05_TMP/state" HOL4_SCRATCH="$TASK05_TMP/scratch" \
  "$TASK05_ROOT/bin/build" -t --seq=tools/sequences/upto-parallel
```

Installed prover smoke checks depend on executable availability and may need
explicit `HOL4_EPROVER_EXECUTABLE` and `HOL4_Z3_EXECUTABLE` settings for
compatible frontends. The retained TASK05 run used explicit tested frontends
and its recorded HOME. The outer build environment lacked the example
state/scratch settings; the HolyHammer Holmake selftest rule supplied its own
temporary `HOL4_HAMMER_DIR` and `HOL4_SCRATCH`. Its build leader and routine
selftest returned zero;
the strict supervisor reported failure as described in the TASK05 handoff.
Preserve temporary files until failures are diagnosed. Generated theory outputs
use an owned temporary directory and a failed process can leave outputs behind.

For the separately tested cross-process debug allocation fixture, from the
checkout root:

```sh
cd src/holyhammer/debug-output-test
../../../bin/Holmake
python3 -B concurrent.py
```

The source-bound instrumented debug interruption and I/O failure procedure is
in `tools/task05-debug-fault/README.md`. These are separate tests; the
instrumented procedure requires its own reviewed stage and runtime authority.

See `developers/task31/TASK05-foundation.md` for source provenance and the
bounded scheduling/reconstruction handoff. No effectiveness or selection-performance
claim is made by these support tests.
