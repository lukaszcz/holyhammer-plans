# TASK07 active merge preservation plan — review draft

This is a proposed checkpoint, not a capture or completed preservation.
The task-owned worktree remains untouched. Obtain independent review and
confirm the source owner is idle before any capture. Do not commit, reset,
clean, resolve, or alter its index, worktree, refs or merge state.

Observed on preparation: worktree `.agent-files/task07-main-adapt-worktree`,
symbolic ref `refs/heads/task07-main-adapt`, HEAD
`4412c61b667836afeb6402f6be20b03a771a4692`, MERGE_HEAD
`5652a314a9aa7990eed191f17f77a75bf9ac7ba3`, common Git directory
`/home/lukasz/work/HOL/repo/.git`. There are 959 staged paths, 17 unstaged
paths, no unmerged entries or untracked paths in the observed status. The
staged set includes 33 binary diff entries, one symlink and existing tracked
`.task12-evidence`; 892 distinct changed staged blobs total 61,497,265 bytes.
These are observations, not constants to silently assume at capture time.

## Capture boundaries

1. Create a new exclusive task-owned directory under
   `.agent-files/tasks/evidence/TASK_07/` for this capture, after checking
   capacity separately on the destination and scratch filesystems, including
   aggregate staged blobs, patches, raw files and reconstructed objects.
   Preserve any existing directory or failed attempt; do
   not overwrite. Keep scratch reconstruction in a separate `/tmp` directory.
2. Run Git read-only with `GIT_OPTIONAL_LOCKS=0`, `GIT_NO_REPLACE_OBJECTS=1`,
   `GIT_CONFIG_NOSYSTEM=1`, a task-owned empty `HOME`,
   `GIT_CONFIG_GLOBAL=/dev/null`, and command-scoped settings disabling
   fsmonitor, external diff, text conversion, hooks and signing. Pin executable,
   absolute worktree, Git directory, common directory, object format, index,
   branch, HEAD and MERGE_HEAD; reject an unexpected mapping or identity.
   Reject active clean/smudge/process filters and other configured programs
   affecting captured paths; inspect effective attributes and configuration
   before running any diff or reconstruction. Disable replacement objects,
   hooks and optional locks throughout. Verify index existence, no
   unmerged/intent-to-add entries, unusual index
   flags or untracked files. Record the complete NUL-delimited status and
   staged/index listings, not just counts. If inputs differ from this draft,
   stop and review the new inventory instead of excluding changes.
3. Snapshot exact index bytes and file mode before any operation, with SHA-256;
   preserve MERGE_HEAD, MERGE_MSG, MERGE_MODE and ORIG_HEAD as individually
   present-or-absent, with bytes, mode and hashes. Save exact HEAD/ref data,
   common Git/object directory location, Git executable and version. Verify
   that copying and every Git command leave source index bytes and mode intact.
4. Retain complete staged and unstaged patches separately: `git diff --cached
   --binary --full-index --no-ext-diff --no-textconv --no-renames HEAD` and
   `git diff --binary --full-index --no-ext-diff --no-textconv --no-renames`.
   Preserve exact output and exit status. Record full raw `-z --no-abbrev
   --no-renames` inventories, index entries/stages, status, and path modes;
   do not parse pathnames with line-oriented shell tools.
5. Store all distinct changed stage-0 blob bytes by Git object ID from the
   index, including symlink blob bytes, plus an index path/mode/object mapping.
   Reject non-blobs or unsupported stages. Independently recompute each Git
   blob ID and SHA-256. Store exact working bytes, mode and SHA-256 for every
   unstaged path; use `lstat` and reject unexpected special files or symlinks
   there. These raw copies guard against Git conversion and binary-patch loss.
   Do not traverse or copy ignored files: enumerate the exclusion policy and
   state that ignored runtime/build data and unrelated user data are excluded.
6. Re-read HEAD, MERGE_HEAD, branch, index bytes/mode, status, staged/unstaged
   inventories, and every captured working file/hash/mode at the end; stop on
   any mismatch. Owner quiescence is required: equality at endpoints cannot
   rule out an intervening change-and-restore. Preserve a failure receipt and
   partial output on any error; never label it verified.

## Reconstruction and limits

Use only a fresh scratch index, scratch worktree and scratch object directory,
with the existing common object directory as a read-only alternate. Seed the
scratch index from the pinned HEAD, apply the staged patch with `git apply
--cached --binary` and compare its entire stage-0 path/mode/OID map to the
saved index map; validate every stored changed blob against its object ID. For
the 17 unstaged paths, materialize their index blobs in a scratch worktree,
apply the unstaged patch with Git conversions disabled, and compare all final
working bytes and executable modes to the independent raw copies. If patch
application is incompatible with an attribute/filter or source form, retain
the exact raw inputs and report that reconstruction failed; do not modify
the source or claim successful verification. Do not invoke unrestricted
checkout, reset, clean, gc, or commit in either original repository.

Save commands, exact exit codes, manifest and independent SHA-256 hashes for
every captured item, including inventories, patches, source-index copy,
merge-state files, blob and working copies. Hash a deterministic manifest of
paths, types, modes, sizes and hashes, fsync payloads and manifest before an
exclusive success marker, then fsync the destination directory and parent.
The seal is independently recomputable; a post-publication check must succeed
before describing the checkpoint as verified. Preserve failed attempts.
If both `VERIFIED` and `FAILED` exist, treat the attempt as failed; a failure
after marker publication must never be interpreted as a successful capture.

This is a source/index/merge-state checkpoint, not a complete standalone Git
repository, runtime backup or ignored-data backup. Base commits and unchanged
objects remain dependent on the existing common repository; the stored patch,
changed index blobs and exact dirty working bytes provide independent recovery
material for the task-owned changes. Verify availability of both pinned commit
objects, but do not claim their object histories are archived by this plan.
