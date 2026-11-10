# Independent review — captured setup workspace reader

PASS. No actionable finding.

Reviewed exact commit `e9bba29301afdda9ab67ac725f58c389b1066f88` against
selective6521 seam `e7d7ccd2d32dde1fe8c527b648f00f6fe1584f8c`.
The ONLY changed tracked file is captured-setup-test/run.sh,11 additions and
three deletions. Exact committed patch SHA256:
`63cf8a9d6f1f84a8850e6c546eb29f0b9abefc1ed5ff64d0d81d6b43f72b454e`.
No product source or assertion file changes are present. Guidance overlays
are excluded. Bounded source/receipt inspection only; no reviewer native,
profiling, requalification or repeated harness execution.

The new injection targets the single existing new_identity_workspace result
record. It adds a private test_read method under the SAME workspace lock as
seal/reserve/release and returns current sealed occupancy used, not its high
water mark. NONE raises the existing unsealed-workspace Internal error;
it cannot hide a missing publication seal behind a default value. The method
lexically captures only scalar occupancy and its lock. The IdentityOwner
record is unchanged; the existing test hook receives #test_read workspace
from the exact workspace whose reserve/release methods the owner publishes.
No decode meter, renderer, materializer or view getter is captured.

The measurement remains meaningful. Each iv_case snapshots the current hook
FUNCTION after decoding its owner; later cases changing the global hook do
not redirect that saved reader to another owner's quota. Existing before/
after checks therefore still observe the tested owner's actual reserve/
release balance across interruption, denied attachment, namespace rejection
and retry. Tests call the reader after publication; no workspace lock is held
across their attachment actions. The reader does not mutate quota, affect
admission, reseal it or change the final baseline. Existing51 assertions are
byte-unchanged, including exact model/rank parity and no-render requirements.

Independently verified all23 declared retained PATHMAP files and all19 SOURCE
pins through retained controls/inputs or the two declared borrowed runtime
files; exact SOURCE/raw hashes; staged method/hook scope; exact one-file
committed patch;51 actual OK lines; explicit CAPTURED_SETUP_CHECKS51 marker;
and primitive exit0. The single captured-setup process uses the frozen local
stage with explicit A HOLDIR/hol.state and no prerequisite rebuild. The
normal015 INCOMPLETE closure and zero-runtime-check compile failure are
retained under failed-normal015; they are not relabelled a whole-workflow
PASS.

This closes the captured-setup-only adapter correction. Unaffected normal015
compile/codec445/direct10/namespace26 evidence may be reused under its exact
source/runtime identities. The parent's normal016 fresh heap, original REPL
and restart phases and final closure remain separate pending work. No
actual binding/readiness, latency acceptance or TASK18 completion is claimed.
