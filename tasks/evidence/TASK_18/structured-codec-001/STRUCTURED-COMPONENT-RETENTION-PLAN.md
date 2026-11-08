# Structured codec component retention plan

Status: plan only. No copy, worktree removal or new validation run is
authorized or performed by this document. Root coordinates final freeze and
cleanup after the remaining default-V2 work.

Retain the complete declared owner evidence tree:

`.agent-files/task18-structured-codec/.agent-files/structured-codec-001/`

under a task-owned retained component directory, for example
`tasks/evidence/TASK_18/structured-codec-001/structured-component-001/owner/`.
Preserve its relative paths, frozen epochs, failed and passing results,
source snapshots, driver patches, stage manifests and actual stage readbacks.
Existing stage .hol/.uo dependency/load metadata is evidence, not a copied
runtime; keep it with its recorded source and manifest.

Also retain exactly the final four-file production/fixture overlay from the
owner worktree, preserving src/holyhammer-relative paths:

- hhLearnDelta.sml
- hhLearnDelta.sig
- delta-codec-test/run.sh
- delta-codec-test/selftest.sml

Use the final approved default-V2 source manifest as the overlay authority.
Do not substitute a later unfrozen live worktree state. The preserved current
signature and capture prefix must remain part of that final overlay.

Before copying, root must confirm that all harness consumers of these paths
have exited and that the retained input epochs are frozen. Capture a bounded
manifest only of this declared evidence tree and four overlay files. Record
each original absolute path, original worktree-relative path, retained path,
byte length and SHA256; include symlink targets without following them into
external dependencies. Preserve the original worktree revision and relevant
result/source manifest pins. No bin directory, hol/hol.state, other heap,
sigobj tree or include-directory runtime dependency belongs in the copy.

After copying, hash-read every declared retained file and compare the entire
finite manifest with the source manifest before deleting anything. Recheck
the source pins to detect concurrent changes. Confirm retained result/source
manifests and their declared actual stages resolve through an explicit
original-absolute-path to retained-relative-path mapping. Original .uo paths
remain historical facts and must not be rewritten inside the evidence.

Only after exact readback and mapping succeed may root remove the source
worktree and verify that the original path is gone while all retained pins
remain valid. A failed readback preserves the original worktree for repair;
it does not trigger another native run. This cleanup adds no functional or
performance acceptance claim and does not invalidate unchanged prior evidence.
