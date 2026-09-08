# TASK_17 — completed

Main commit: `ebe5e8461`. Astra source approval and all issue dispositions are
in REVIEW_17.md; fixes and superseded-run evidence are in FIXES_17.md.

## Captured session contract

`hhLearnSession` captures the already-loaded runtime inventory and actual DB/
namespace theorem values on the foreground owner. Saved, open-generation and
namespace identities remain distinct. Initialization also supports a loaded
heap with no current open theory. Current-source certification checks the
actual Context pointer, sorted namespace names/theorem identities and dirty
state, including silent restore. Namespace extraction reuses the existing
compiler-typed `mlThmData.unsafe_namespace_thms` getter; no runtime theorem cast
is introduced. Namespace-facing calls must remain on the foreground owner.

Each fresh Context.Data view token owns one source memo. Explicit handles and
snapshots retain it; unheld cycles are reclaimed. Process service identity,
diagnostics and coalesced notifications survive logical restore without a
process-rooted source-history list. Alias groups preserve first-binding
identity and source order. Hooks update bounded request/diagnostic state only;
scan completion fences event, missed-notification and failure counts.

Anonymous captures retain their source, complete goal/hypotheses, ordered
actual premise bindings and unresolved inputs. `transition_anonymous` retains
all inputs and computes exact destination identities. Promotion shares one
comparison helper and verifies actual constant/type freshness, statements,
classes and complete ordered dependencies. Unresolved inputs stay explicit.
`load_captured` and `assemble_captured` use captured contexts synchronously;
TASK_18 owns scheduling, worker execution and immutable model publication.

Theory owns a context-relative completed-export receipt. It retains the
actual scrubbed segment and coherent parent/signature/graph roots, types and
constants; exported outputs reuse those inputs. The narrow metadata capture
uses existing read-only enumerators in Context.gen_update, without nested
mutation, hooks, formatting or I/O. Receipt publication follows file commits
and sealing and requires matching serialized/current roots. An ineligible
receipt is withheld without adding an export exception. Graph changes
invalidate the live receipt; old snapshots retain exact hash/parent reads.
No early graph insertion, kernel primitive or serialization format change.

## Test support and validation

`hhLearnSessionProbe` generates an instrumented copy of actual source under a
temporary path, executes it and removes it. Its startup Context reference
supports the no-current-theory regression without altering old harness flow.
Small scan-action and weak ownership-marker seams cover deterministic missed
notifications and snapshot/handle retention. New lifecycle tests run only in
the parent harness; every original test call and flow is preserved.

- Final ordinary-heap focused execution: 20 groups, exit 0, unchanged sources.
  `/tmp/holyhammer-task17-final-focused/checked-20260908T190352576752Z.json`
  and its matching `.log` contain exact command, timestamps and hashes.
- Final independent Astra review: SOURCE APPROVED, all R1–R18 and parent
  P-INIT/TRUTH concerns resolved, no new findings. See REVIEW_17.md.
- Mandatory `bin/build -t --seq=tools/sequences/upto-parallel`: exit 0,
  2026-09-08 19:18:52–19:54:41 UTC, standard kernel on Linux.
  Complete HolyHammer harness: 2,125 passing checks, including all 19 new
  Task17 groups. Seven approved source hashes remained unchanged.
- Final evidence: `/tmp/task17-parent-final-status.json`,
  `/tmp/task17-parent-final-broad.log`,
  `/tmp/task17-parent-final-holyhammer-selftest.log`, and
  `/tmp/task17-approved-source.json`. HH/postkernel h4pedant and whitespace
  checks passed during the final reviewed Sol pass.

No Task17 acceptance work remains. Next: TASK_18_session_worker.md. A Context
view token alone does not detect ordinary ML namespace rebindings; foreground
certification must close that gap before publishing worker-built generations.
