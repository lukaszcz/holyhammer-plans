# Maintained persistence and SHA selftests

The new `src/holyhammer/persistence-test/run.sh` was run against the matching
`/tmp/task17-authority-fix-kernel` runtime, using the integration worktree's
frozen production sources. It passed the filesystem fault suite, local DB and
graph authority seam, bootstrap, and real-`mlThmData` observed replay in
separate processes. The filesystem suite used `hol.state`, including its
same-entry-point task-owned children; authority cases used `hol.state0`.
Command and output:

```sh
HOLDIR=/tmp/task17-authority-fix-kernel \
  .agent-files/task17-integration/src/holyhammer/persistence-test/run.sh
```

See `task17-maintained-harness-001.log`. The script uses a private temporary
stage and removes it on exit. The HOLSELFTESTLEVEL build target places this
runner after the existing observation suite.

The new `src/postkernel/Holmakefile` `postkernel-selftest.log` target passed
with Poly/ML and `HOLSELFTESTLEVEL=1`, using a private directory containing
that Holmakefile and the exact SHA sources:

```sh
HOLDIR=/tmp/task17-authority-fix-kernel HOLSELFTESTLEVEL=1 \
  /tmp/task17-authority-fix-kernel/bin/Holmake postkernel-selftest.log
```

See `task17-sha-maintained-004.log` and `postkernel-selftest.log`. Moscow ML
also compiled `TheorySHA256.sig`, `TheorySHA256.sml`, and `selftest.sml`,
linked `TheorySHA256.uo selftest.uo`, and passed the same routine vectors;
see `build.log` and `test.log`. The long exact-16-MiB vector remains opt-in
with `HOL_SHA256_LONG_SELFTEST=1`; its earlier separately retained execution
is not repeated here.

Two earlier setup attempts (`task17-sha-maintained-001.log` and `-002.log`)
stopped because Holmake auto-selected the main checkout's stale configured
runtime from the nested worktree. The private source directory avoids that
path issue. No broad integration build was rerun. `source.sha256` identifies
the new target and runner inputs.
