# TASK17 integration iteration 001

Runtime: `/tmp/task17-authority-fix-kernel`, reusing its previously passing
kernel and then building the `upto-parallel` sequence. `bin/hol.state0`
SHA-256 was `e90491acccd3d7b750804068206c07b49863539d635084c3dcf4d2cf1b970f34`;
`bin/hol.state` was
`6c3df8b19cf8d477fcd48cce18634acc77a70e5e3d90113cfc34ec0245088e68`.
Inputs were frozen while each test consumed them. The baseline main commit
was `a867e3d81c`, plus the integration worktree's TASK17 sources. The tested
`hhLearnDelta.sml` SHA-256 was
`66cda7394022da8a8b6140911b1376a9a0e32b391b0004eb1804e7290e464cda`;
`hhDeltaIO.sml` was
`2f9a3c3ef9148f97d9372b03480cb9c03f37e93dddd3abf75f7e8091dd072365`;
`hhAuthority.sml` was
`42285a182afcfabc70515b7da4d2f0c4554f12dd93d0385f0bf8a81e78b0a79a`;
and `hhGlobalObserver.sml` was
`9392dab66f9ed8937c731ba7626425570b93b8c303607288e19f15490773507d`.

- `bin/build -t --seq=tools/sequences/upto-parallel` first failed pedant;
  reviewed formatting was applied and it was rerun. The second run passed
  earlier kernel, library, AI and process targets, then failed the main
  HolyHammer selftest. Its diagnostic rerun identified inherited `HOLDIR`
  pointing to a different checkout whose configured child runtime was absent;
  the retained diagnostic shows the actual child errors. The full build did
  **not** pass and its earlier child-dependent results must be interpreted
  with that environment issue in mind.
- With `HOLDIR` set to the integration runtime, the unchanged main
  HolyHammer selftest passed. Its log is
  `task17-holyhammer-selftest-rerun-002.log`.
- Reusing that passing result, `HOLDIR=/tmp/task17-authority-fix-kernel
  HOLSELFTESTLEVEL=1 ../../bin/Holmake observation-selftest.log` passed the
  scheduler target but the NB target failed at `hhLearnDelta.extend_context`
  with `capture environment is not current`; this is an open integration
  regression. Observation was then run independently with the declared
  `hol.state.min` and passed. See `task17-integration-remaining.log`,
  `nb-selftest.log.failed`, and `task17-observation-independent.log`.
- `HOLDIR=/tmp/task17-authority-fix-kernel HHDELTA_SOURCE=<integration
  worktree>/src/holyhammer delta-integration-test/run.sh` passed ten checks
  for the real filesystem, grouped codec, exact NB counts and rankings,
  corrupt data, publication failure phases and reset fencing. It uses the
  test-only authority, not the production issuer. See
  `task17-integration-nb-003.log`.
- With `HHDELTA_AUTHORITY_SOURCE` also pointing at that frozen holyhammer
  directory, `delta-integration-test/run-restart.sh` passed its five fresh
  processes with the real authority and real `mlThmData`: compatible restart,
  changed-lineage inactive retention, observed-command capture, exact-pointer
  namespace ABA, failed-command callback discard and revocation after a
  callback failure. See `task17-integration-restart-002.log`.
- The restart fixture's fixed expected heap imports were derived independently
  by replaying the declared numheap and boss dependency lists through
  `Meta.loadPlan` with a recording callback and the kernel heap. The retained
  `heap-plan-selftest.sml` and `task17-plan-check.log` record that derivation;
  the observed reader ledger was used only as a cross-check.

These results describe this iteration and do not certify subsequent source
changes or satisfy the remaining TASK17 performance and NB checks.
