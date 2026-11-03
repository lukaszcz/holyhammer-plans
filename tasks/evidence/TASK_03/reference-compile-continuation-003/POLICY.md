# Parent dependency-cache overlay — diagnostic continuation proposal

The prior local compile failed with EROFS immediately after Holmake announced
scanning `src/AI/machine_learning`. A narrow strace attempt was blocked by
`PTRACE_TRACEME` and `PTRACE_SETOPTIONS` EPERM and did not establish the denied
path. Source inspection shows `get_direct_dependencies` may call `runholdep`,
which writes a `.hol/make-deps` file in scanned directories. The parent cache
is one plausible cause, not a proven cause.

For a separately reviewed fresh continuation, preserve the unchanged 007
runtime as read-only and create a new small owned scratch directory containing
fresh copies of the eight exact final source files and the 19 regular files
currently in `src/AI/machine_learning/.hol/make-deps` (observed total 9,841
bytes). Hash/mode/inventory that parent cache before copying and compare again
before and after the process. Bind the reference scratch directory over the 007
logical reference path and its parent-cache scratch copy over the parent's
existing make-deps path; both binds are writable scratch, all other ordinary
runtime paths remain read-only. Preserve parent-cache originals, overlay
before/after and any failure; do not copy the entire parent or runtime. If a
further write is required elsewhere, stop and review it; never broaden the
writable scope silently.

Run only the same 007 Holmake local `selftest.exe` target with `--nolmbc`,
`--no_preexecs`, `--no_prereqs` and the explicit 007 `hol.state`. Bind
`/dev/null` and `/dev/urandom` as separately tested device exceptions, with
ordinary-path-only containment scope. Check source, Git, 007 declared runtime,
tool, overlay and live resources, bound time/output and monitor disk; retain all
receipts. A clean compile is not source/object/loader proof until separately
inspected, and no HOL selftest/fixture is authorized by this step.
