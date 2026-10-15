# TASK_30 handoff — reviewed, sealed experiment inputs

Task30 landed in Main as `5652a314a9aa7990eed191f17f77a75bf9ac7ba3`
on 2026-10-15. All three acceptance criteria passed. The separate Main
validation policy remains intact; private prerequisite commits did not land.
The requested08:00UTC landing deadline was missed.

## Inputs and commands

Retain the frozen runtime checkout:
`/tmp/holyhammer-task30-streaming-preparation-20261014` (W), HEAD
`986b4a701741b27b5e75b0177bcaa477ff049768`, tree
`91e3ae41c8dd0ed3e32172b265ff30177248cd11`.
R is `W/.phase4-preflight/final-serial`. Native producing source is
`e4dfde314d1ed495a5f5416a661ddeaf318ed2b2`; subsequent changes are Python,
tests and documentation. Main has identical implementation bytes plus its
separately landed repository validation policy.

The certificate and exact downstream commands are:

- `W/.phase4-preflight/PREFLIGHT-CERTIFICATE.md`
- `W/.phase4-preflight/HANDOFF-31-33.md`
- `R/seal.json`, `R/readiness/seal.json`, `R/preparation-complete.json`

Run from W with `HOLDIR=W` and `PYTHONDONTWRITEBYTECODE=1`. Task31 uses
`tools/hammer-readiness run R/readiness --batch-size 4`, then `report`.
Task32 uses `tools/hammer-phase4 run R paired`; Task33 uses `run R restarted`.
Use the absolute paths and exact commands in the retained handoff.
Preserve W, the canonical base in
`/tmp/holyhammer-task30-implementation-20261009/src/holyhammer/basedata`,
`/tmp/task30-pinned-provers`, logical support paths and configuration state.
Do not edit sealed inputs in place or repeat preparation for another receipt.

## Acceptance evidence

All nine plan12.1 groups have applicable executable coverage indexed in the
certificate. Retained kernel, Linux process/crash, prover16/16 and unchanged
component results were reused. Affected compiled sanity passed with all six
native consumers rebuilt; ordinary818s passed. Streaming/canonical/ownership
and changed Python integration have focused passing regressions.

Full279-theory preparation produced eight fixed episodes,638 measured goals,
1412 updates, seven profiles and44 absolute32-unit restart boundaries.
Both independent store/model setup arms passed, with16 initial layouts and
32 distinct stores. Real readiness cache preparation passed; successful
continuation0/2:32:56 includes two fresh native setup dry-runs with identical
setup SHA256c905ac0b9380d421f6e3244548bbffb85b752e7082aefe1e53b6db6639dbe2f5.
No readiness observations or held-out outcomes were produced.

The independent complete review and both separate fixes are recorded in
[REVIEW_30.md](REVIEW_30.md) and [FIXES_30.md](FIXES_30.md). Root upgraded
the anchored retained top seal to v2 without repeating native preparation,
the two-hour readiness initialization or the successful setup dry-run.
Readiness seal bytes stayed identical. The new completion receipt binds
the actual setup and retained success evidence. Final real verification
returned0,1:40.99; exact command/log/time/exit are under
`W/.phase4-preflight/evidence/review-fixes/final-verify*`.

Top identity:
`2c7385258bab2ca3e5cc70820d19372cd901702583f756a69e83f822e5d27d6c`.
Readiness identity:
`f23551a2cf2364d03dcab4d6c3a5abee971f6f3df144f5b9b194e9a0478c99a5`.

Task31 and Task32 are unblocked. Task31 must still obtain all80 real
observations and meet both p95<=10s gates; preparation duration is not a
readiness result. Tasks32–34 and Phase4 completion remain pending.
