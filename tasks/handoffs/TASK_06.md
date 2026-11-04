# TASK06 handoff

The develop-rooted integration candidate is
`5e1ddb7c46e4dc330a23c144c69faeb1cb0cc510` in
`.agent-files/task06-current-worktree`, rooted at develop `4412c61b6` and
current main `061f00517`. It includes reviewed scheduler cleanup and interrupt
fixes, per-invocation reconstruction limits, captured name/theorem bindings
scoped to each exported problem, the symlink-safe selftest cleanup correction,
and full-harness test-scope qualification. Documentation-only checkpoint
`3990166a6` updates `developers/task31/TASK06-support.md` with final validation
scope; compiled sources remain those of `5e1ddb7c4`. The reviewed result landed in main commit `b286adca1`.

`evidence/TASK_06/overlay-integration-001/` records the actual
`bin/build -t --seq=tools/sequences/upto-parallel` command in a private overlay
of the retained TASK05 runtime and the exact candidate source. It exited 0 in
916.45 seconds, ran `selftest.log` normally, and its strict owner reported a
clean final group, no survivor, timeout or interruption, and one adopted child
with zero status. Its pre/post lower and candidate inventories are identical
(SHA256 `1ffed9b93929682b8bf5ccdb1cc7baf45b7f7743d0fc68581299fd6d3ef83f21`).
The retained `selftest.log` SHA256 is
`1ad329233b657f76ed0127e8c679dcd72c3d29c3cf2dc6d6ed14c0e74d5b720a`.
Vampire and Zipperposition were absent; optional hhEval and expensive Phase4
integration were disabled. This strict-owner pass is separate from the scoped
full-overlay observation below.

`evidence/TASK_06/full-validation-006/` records the affected full HolyHammer
selftest against an independently verified private source overlay. Its only
source derivative changes the selftest repository-directory binding to that
overlay; helper tools and runtime inputs are frozen separately. The build and
47-test readiness-driver probe returned zero with clean strict owners. The
full selftest returned zero, required scheduler assertions and readiness
fixtures passed, and source/runtime/loader postchecks passed. Its strict owner
nevertheless recorded a group surviving its leader and 15 adopted descendants
(12 SIGKILL, three zero); final group was clean, no timeout or live descendants.
Their individual origins are not established, so this is not a strict-owner
pass. Vampire and Zipperposition smoke tests were skipped because absent;
optional hhEval and expensive Phase4 integration were disabled. Earlier
full attempts and diagnoses remain under `full-validation-001` through `005`.

`replay-backend-002/` used a source-bound instrumented derivative that records
parameters then delegates to the real named/string replay and minimization
backends. Its eight assertions passed, including real returned tactic execution
and removal of a redundant named premise. This shows argument forwarding and
normal replay, not a measured elapsed-time enforcement guarantee. The
controlled scheduler tests additionally cover overlapping limits, startup
interruptions, cleanup failure, and cross-slice premise rejection. The earlier
`service-free-closure-002/` run is diagnostic only. The final-source
`service-free-final-002/` stage loaded sixteen support modules with no learning
service modules, passed real supplied-resolver export/prover/replay under a
clean owner, and retained matching pre/post source/runtime and loader graph
identities. It reuses the existing HOL heap and foundation; it is not a claim
that the foundation contains no other components. See `evidence/TASK_06/`
for source, runtime, loader, process-owner and failure receipts.

TASK07 may use `hhSchedule.run_in_resolved` with an owned root, options,
rankings and a resolver. Resolution is captured at export and replay is limited
to the producing problem's exported names. This call does not require a
learning service in the tested support closure. Existing public
`holyHammer` learning entry points remain present; no retirement or completed
direct-selection work is implied. The final source and evidence were independently reviewed before landing.

After reviewed space cleanup, the large compiled executables from the six
full-validation stages and five overlay-upper helpers were removed. Their
recorded hashes, source, manifests, loader descriptors, raw logs and owner
receipts remain, but the 006 stage and raw overlay executables are no longer
available for direct rehash or exact replay. See
`evidence/TASK_06/retention-audit-001/RECOMMENDATION.md` and its per-file
removal receipts for exact scope and reconstruction limitations.
