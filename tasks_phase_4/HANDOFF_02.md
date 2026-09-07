# TASK_02 handoff

Added the kernel-neutral API
`dest_abs_using : (string -> bool) -> term -> term * term` to `FinalTerm`.
The standard kernel factors its existing abstraction opener over the supplied
name predicate. It consults that predicate only after detecting a free-name
clash; ordinary `dest_abs` supplies the live `inST` predicate. The experimental
kernel preserves direct named-abstraction decomposition and ignores the
predicate. Existing non-abstraction error origins and messages are unchanged.

`src/1/selftest.sml` covers clash-controlled freshening, live-term-signature
freshening by ordinary `dest_abs`, bound occurrences plus alpha-equivalent
re-abstraction, a nested abstraction returned as an actual lazy closure by
`Thm.Beta`, no predicate queries without a clash, and exact non-abstraction
errors. The shared tests branch only on `Thm.kernelid` where the two kernels'
documented representation behavior differs.

Validation used fresh `src/bool` products before each kernel switch:

```text
(cd src/bool && ../../bin/Holmake clean)
bin/build --expk -t --seq=tools/sequences/upto-parallel
(cd src/bool && ../../bin/Holmake clean)
bin/build --stdknl -t --seq=tools/sequences/upto-parallel
tools/h4pedant/h4pedant src/prekernel src/0 \
  src/experimental-kernel src/1
git diff --check
```

Both sequences ended `Hol built successfully.` Logs are
`/tmp/holyhammer-phase4-task02-expk.log` and
`/tmp/holyhammer-phase4-task02-std-final.log`. Each log shows fresh
`boolTheory` and `coreboolSupportTheory` generation and `src/1/selftest.log`
passing. The resulting kernel-specific `src/1/selftest.log` was inspected after
each run and contained all five new `dest_abs_using`/`dest_abs` test labels.
Both sequences also passed the snapshot harness and HolyHammer selftest.

The final h4pedant log is
`/tmp/holyhammer-phase4-task02-pedant.log`; it is empty with exit status 0.
`git diff --check` also passed. The checkout is configured and built with the
standard kernel. No TASK_03 feature traversal changes are included.
