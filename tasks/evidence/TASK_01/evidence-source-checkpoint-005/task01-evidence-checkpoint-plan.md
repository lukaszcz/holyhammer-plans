# TASK01 evidence checkpoint: pre-mutation plan

No staging or commit has been performed. This is a narrow WIP preservation
checkpoint in the **nested** `.agent-files` repository, not the outer HOL
repository, not TASK01 completion, and not an off-host backup.

The exact 135 regular files, their sizes, filesystem modes, SHA-256 hashes and
expected Git blob SHA-1s are enumerated individually in
`/tmp/task01-evidence-checkpoint-manifest.json`: 15,059,896 bytes in total,
all mode 0664 / Git mode 100644. Scope is precisely the TASK01 handoff,
`CURRENT_REAUDIT.md`, `RECOVERY_CANDIDATES.md`, the seven source-checkpoint
receipt directories, the bounded branch-attachment receipt directory and the
failed slice-001 receipt directory. All are currently untracked, with no
ignored entries in that explicit set. The manifest is an exact file list,
not permission to stage a parent directory or newly appearing files.

The nested repository was observed at branch `refs/heads/task24-v11-closure`,
HEAD `bb6ef430794261d4959424d2d1a96a128bb225a4`; its `.git/index` is 87,842
bytes, mode 0664 and SHA-256
`eed12a0f9c52c3990c62e685d10497440c9a85a82485826234293b40e8190642`.
There are 743 stage-zero index entries, all flags zero, and no staged changes.
The five checked attributes (filter/text/eol/ident/working-tree-encoding) are
unspecified for every listed path; sanitized Git config showed no filters.
Seventeen preexisting tracked files are modified, including plans, task index,
TASK18 material and `tasks/PROGRESS.md`. They are **excluded**. All other
untracked or ignored paths, large artifact trees, and `PROGRESS.md` are excluded
even if nearby. Do not modify, stage, reset, commit or remove them.

Before any mutation, secure owner quiescence and independently review every
listed file and receipt, including the original-index copies and failure log.
Recheck canonical show-toplevel/git-dir/common-dir/index, branch/HEAD and index
hash/mode, all 743 index stages/flags, exact empty staged set, complete status
and unrelated tracked diff, all 135 file paths/types/modes/hashes and attributes,
and absence of configured filters. Re-enumerate only the declared receipt
directories; any new, missing, ignored or nonregular object is a stop. Verify
the manifest file itself and create a NUL-delimited file of its literal paths
in a fresh exclusive task-owned receipt directory outside the 135-path set.
Copy and read back the original nested index bytes/mode and record all checks;
the receipt is recovery evidence, never an automatic restoration instruction.

Use an allowlisted `env -i` as for prior checkpoints, with
`GIT_CONFIG_NOSYSTEM=1`, `GIT_CONFIG_GLOBAL=/dev/null`,
`GIT_OPTIONAL_LOCKS=0`, and command-scoped hooks/fsmonitor/signing disabled.
The only allowed staging primitive is a literal path list equivalent to:

```sh
git -C "$AGENT_REPO" --literal-pathspecs -c core.hooksPath=/dev/null \
  -c core.fsmonitor=false -c core.autocrlf=false add \
  --pathspec-from-file="$TASK01_NUL_PATHS" --pathspec-file-nul
```

Before committing, require the complete staged NUL path set to equal the 135
manifest paths exactly, verify every staged blob's actual bytes, SHA-256 and Git
mode against the manifest, recheck all working bytes and exact branch/HEAD, and
confirm the preexisting unrelated tracked changes remain unstaged and unchanged.
Recheck these conditions immediately before the commit; stop on any drift.
Then commit only that verified index with `commit.gpgsign=false` and hooks off.
Verify parent/ref, `HEAD^..HEAD` exactly 135 additions with expected blob bytes
and modes, all included working bytes, and unchanged unrelated status/diffs.

On interruption or any failure, retain all receipts and inspect HEAD/index and
working tree; do not reset, restore, clean, retry or assume no commit happened.
This plan does not authorize use of the `--no-checkout` draft worktree index,
which reports unrelated deletions. No build or benchmark is required.
