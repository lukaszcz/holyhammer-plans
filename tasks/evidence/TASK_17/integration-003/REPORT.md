# TASK17 integration iteration 003

The NB selftest passed from its declared `src/holyhammer/nb-test` working
directory, with `HOLDIR=/tmp/task17-authority-fix-kernel` and the target's
`hol.state.min` heap. The test uses the reviewed deterministic alias pool
while retaining the existing full-pool parity check. Both alias checks and
the remainder of the suite passed; see `task17-nb-alias-fixed-001.log`.

The command followed the `nb-selftest.log` target's recipe: clean its local
`.hol`, run `Holmake selftest.uo`, then run `bin/hol --gcthreads=1 --maxheap
4096 run --holstate=<runtime>/bin/hol.state.min selftest`, and clean the
local generated outputs. Invoking the dependency target directly would have
rerun the already passing full selftest and scheduler suite because the codec
source was newer. No earlier passing suite was rerun.

The tested `nb-test/selftest.sml` SHA-256 was
`8fd0179209669412c62579f3f789e0ff928e4f0b6ba154303161516cb8ea2767`;
`hhLearnDelta.sml` was
`4cb45e1d40397b4212103b59a1b441d59d19b8719926f0077739870206c54d72`.
