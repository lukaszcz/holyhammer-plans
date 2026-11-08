# Independent coarse V2 profile source review

Status: APPROVED corrected002 controls with immutable001 probes. The one
analyzer finding is closed; no remaining source findings. Native/profile
acceptance remains pending and diagnostic-only.

Verified probe SOURCE001
`3af9f44a937c4ae7990bd66175ab0ad577d9371cd19ad5efbac4b2af79f6282e`
and all41 declared source/control/metadata pins, eight normal A base pins,
SUBSTITUTIONS19aa8923 and exact private three-source patchd3347969. Final
control SOURCE002 is
`e39a1fb5f7f99cc77d24bd61f7e7b013e27e0be283e5e3d550d35430af04a651`;
all12 control pins and all41 referenced immutable001 pins match. Normal A
codec36983be5 is unchanged.

Private IO/D/NBData signatures equal their normal signatures. Explicit .ui/.uo
source endpoints and normal/private hashes match the substitution map. The
build command preloads the existing helper, private IO, private D, private
NBData, then the normal-HH role, using their declared module paths and actual
.hol/objs metadata. Normal24 binding is explicitly REFERENCE baseline only;
it does not represent substituted implementations as unchanged consumption.
Final execution must retain this map and actual build/load evidence.

The helper is byte identical to the retained old003 prefix. Probes wrap whole
existing expressions only: IO load, CRC, V2 parse/layout/length/key/certificate/
row/replay/projection windows and existing NB prepare/worker/attach work.
No per-node, goal, row or memo clock/counter is introduced. Reversing the two
candidate probes and local path change restores the complete M-resume role.
Passing semantics, current fences, debits, replay ordering and candidate
workload remain unchanged. Helper capture preserves an original body error
ahead of timer/output errors; row insertion is locked and emission occurs
once after public load/fork-join returns.

The analyzer requires exact nonempty major samples and their actual parent
containment/serial ordering. Missing clone execution cannot pass from baseline
metadata alone. For this fixed one-owner M and single public acquisition,
planned counts are assertions checked against actual intervals; an unexpected
second decode or refresh is rejected, never silently treated as one sample.
CRC is subtracted from parse before forming eight exclusive wall buckets;
nested checked-restore detail is separately reconciled. NB worker overlap is
inclusive; CPU/GC can include other threads and are never added as exclusive
wall buckets. Profiling overhead stays in explicit residuals.

Finding closed:001's analyzer incorrectly required serial prepare before IO.
Actual public load reads IO first, then prepares and forks numeric/acquire.
Reported immediately and confirmed by root. Corrected002 requires
IO.finish<=prepare.start and prepare.finish<=min(numeric.start,decode.start),
retaining public containment, join-before-attach and overlap checks. Verified
exact correction delta
`da2f44e0a97380a0a32ee05e5cd71e68345c986b029da6dcac316df18437a1bb`.
Replayed only the existing pure attribution tests: corrected physical order,
negative former wrong order, missing sample, nesting and overlap cases pass.
Immutable001, including its old analyzer, remains unchanged and unexecuted.

The002 binder/runner/verifier/map/semantic inputs equal001 byte for byte;
commands only redirect new images, rows and control execution to002 while
reusing001 preloads. All declared immutable dependencies verify. Corrected
clock/oracle checks still require the same fixed M6785fa0b, full8192 projection,
eight goals, all160 rankings, 279 theories and actual preload14. The actual
build-state ledger path matches the phase name. Python sources parse; output
directories exist and are writable/searchable; no binding/rows exist yet.
One-shot receipts, input/completed-prefix guards and zero-child restart
verification carry forward.

No native child, build, new corpus/prefix or source inventory was performed
by this review. Root grant and final baseline24/substitution sealing precede
the four actual phases. Instrumented timing is phase-attribution evidence,
not ordinary performance acceptance or TASK_18 completion.
