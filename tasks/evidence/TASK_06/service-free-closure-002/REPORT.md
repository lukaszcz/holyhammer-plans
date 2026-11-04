# Isolated HolyHammer support fixture

This diagnostic copied the sixteen source modules and the supplied-resolver
fixture into `/tmp/task06-narrow-N2KcScAk/service-free-002`; it did not include
the existing HolyHammer source directory in Holmake's `INCLUDES`. Source hashes
and generated `.uo` dependency metadata are retained here. The first attempt
failed because the local Holmakefile omitted the explicit `hhScheduleCore.uo`
dependency; its output is retained as `failed-001-selftest.log`.

The second attempt used the TASK05 runtime's `bin/Holmake --nolmbc
--no_prereqs --holstate=<runtime>/bin/hol.state selftest.exe` from the scratch
directory, then ran `selftest.exe` with task-owned `HOL4_HAMMER_DIR` and
`HOL4_SCRATCH` under `timeout 180`. Both returned 0. The fixture exported a
premise supplied by its resolver and replayed the resulting proof; its two
calls returned the same theorem. It does not test a same-name theorem change.

The seventeen retained local `.uo` files list no `hhLearn`, `hhMePo`, `hhEval`
or runtime `sigobj/hh*` dependencies. HOL's existing foundation runtime and
libraries were reused and contain additional files; this is not an audit of
all dynamic loader behavior. `runtime-after.sha256` records HOL, Holmake and
heap identities after this run. Pre-run hashes were printed during preparation
but no durable pre-run receipt was retained, so this diagnostic does not
establish that those identities stayed unchanged during the run. A final
integrated-source test needs a retained pre/post runtime binding. No TASK06
acceptance or full-selftest claim follows from this result.
