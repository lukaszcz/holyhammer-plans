# Workflow erratum for frozen integration batch005

Frozen005 files remain unchanged. Its run.py publishes phase.result.json
before final source verification and runtime-final work. An exit0 field
therefore records the native phase outcome, not completed finalization.
The active Boundary controller also stops on the runner process's nonzero
exit. This receipt defect does not itself invalidate the ongoing build or
require a rerun. Existing result snapshots are in ORIGINAL-STATUS.json;
they have not been rewritten or upgraded to completed receipts.

Use run.corrected.py only when preparing a future batch in its own batch
directory, with its own SOURCE/plan/grant. This artifact directory is not
an execution batch. Do not replace the running frozen005 runner.

The corrected version preserves native_exit separately, records postguard
success or the exact exception type/message, and makes effective exit
nonzero when final guards fail. completed=true is published only after
native success, output checks, source verification, and integration runtime
finalization. Native failures remain nonzero even if later guards pass.
Prerequisites require explicit completed=true and exit0; legacy receipts
are rejected. Exclusive started/result creation still prevents retries.

Six synthetic Python tests cover source-guard failure, native failure,
runtime-final failure, combined failures, successful finalization order,
and rejection of legacy/incomplete/failed prerequisite receipts. Tests use
mocked guard/pin/writes, assert no native/subprocess calls, and touch no A
source, runtime, tool, heap, plan, result, or frozen005 file.
