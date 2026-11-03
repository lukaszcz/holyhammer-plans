# TASK01 current preservation re-audit


**Accepted landing:** nested source/evidence commit `b78aacfdf` and outer
receipt commit `eb2bd3087` were independently reviewed. Local commit-execution
receipts are retained in `evidence/TASK_01/nested-commit-execution-002/` and
`evidence/TASK_01/outer-commit-execution-001/` relative to the tasks directory.
These are concise task-owned receipts. The unrelated working-state baseline,
status and untracked-name list remain only in `/tmp/task01-commit-execution-002/`;
they are not claimed as durably retained or included in the nested commit.
## Current disposition after source captures

The user waived recovery of unavailable historical artifacts as a prerequisite;
the missing paths and identity limits below remain factual loss records. The
original 20 refs and seven reviewed WIP source checkpoints were verified as
described below. Original task-owned preservation records were checkpointed in
nested `.agent-files` commit `3622e117e4eb40e610b066b4f15ea8b047f67815`;
the older list of untracked records at the end of this file describes the
earlier point in time, not their current Git state.

The two active TASK03 worktrees each had seven untracked harness source files.
Their bytes and modes were preserved without changing either worktree in
[task03-source-preservation-001](task03-source-preservation-001/COMPLETED.json).
The active TASK07 worktree's merge/index state and 17 unstaged tracked files
were captured and independently read back in the
[source-only subset](../TASK_07/merge-capture-sanitized-002/SANITIZED.json).
It records branch,
HEAD, merge head, index, staged patch, changed blobs and working files; the
unrelated Git configuration is excluded, while the full original remains local.
Both source captures received independent review. They are
local source preservation only: neither establishes an off-host backup,
preserves ignored runtimes/data, nor claims either active worktree is clean.
The TASK07 capture excludes the base commit objects; its recorded Git refs are
needed with the capture. Preserve the active worktrees and their runtimes until
their owners no longer require them.

Under the amended scope, the source-ref/retained-location audit and compact
inventory identify both usable records and historical losses; the handoff
preserves the superseded-command and independent-improvement watchlists.
TASK01 itself remains a preservation/documentation audit. Current-task inputs
and evidence are not qualified merely by these captures and remain subject to
their respective tasks' rules. The capture records, this disposition and
the current amendment have received reviewed path-limited retention. TASK01
acceptance is recorded in PROGRESS.md.

Observations and source-preservation checkpoints on 2026-11-03. This
supplements, and does not replace,
the 2026-10-21 `INVENTORY.md` and `verification.json`. Old assertions about
paths and clean worktrees describe that earlier environment only. No benchmark,
build, process census, signal, restart, deletion or historical report was run
or changed. No off-host backup is implied.

## Repository identities

- Current source checkout: `/home/lukasz/work/HOL/worktrees/holyhammer`,
  branch `holyhammer`, HEAD `5652a314a9aa7990eed191f17f77a75bf9ac7ba3`;
  ordinary tracked source status was clean during the check. Its `.agent-files/`
  is ignored by the outer repository and is a separate Git repository.
- Current local `origin/develop` is `4412c61b667836afeb6402f6be20b03a771a4692`;
  the historical TASK03/04 pin remains `cccaa27d7099cbadc886983020cbe745db7793f3`.
  No fetch was performed. Do not silently substitute either revision.
- The nested `.agent-files` repository is on `task24-v11-closure` at
  `bb6ef430794261d4959424d2d1a96a128bb225a4`, with existing tracked edits
  to plans, progress and prior task records, and many untracked task inputs,
  handoffs, evidence and artifacts. The outer source commit cannot commit them.
  The task-owned documents and receipts listed in the retention instructions
  below require explicit integration in that repository; do not stage unrelated
  work.
- The replacement worktree HEAD `003065a55e249324f1242a52619dfbb8cf31ee66`
  and current source HEAD diverge at `600cc9f8c754b41044207862907aea57ee1fef9e`.
  Historical task results do not certify the current source tree.

The original 20 checkpoint refs named by `verification.json` were individually
resolved with `git rev-parse --verify` and all 20 matched their recorded full
commit IDs. `tasks_phase_4/REASSESSMENT_CHECKPOINT.json` hashes to
`5a5543721eef07d475a6794751bf4d318e069cc913fb6b5221a708f56bcc5dd5`,
matching the historical receipt. Original path strings in all 20 entries are
absent here, including the former `/home/lukasz/dev/...` checkout. A matching
Git ref preserves committed source identity, not its former worktree, raw data,
untracked files, runtime, or external experiment state.

## Current task-owned source worktrees

The initial inspection found seven dirty task-owned worktrees at base
`003065a55`. Their reviewed, path-limited WIP checkpoints below were independently
verified. Each commit has full parent
`003065a55e249324f1242a52619dfbb8cf31ee66`. Worktree paths are relative to
this checkout's `.agent-files/`; receipt links record the actual included paths,
source/blob identities, original index and checks.

| Worktree / branch | WIP commit and receipt | Preserved scope |
| --- | --- | --- |
| `task17-indexed-worktree` / `task17-indexed-repair` | [`ac0d19fc28298d0f64fab4ece424246350d97555`](indexed-source-checkpoint-001/) | Nine modified source/test files. |
| `task17-slice-worktree` / `task17-slice-repair` | [`635c66fd9a056c28fbbe78bce1f2ee766b73a6c9`](slice-source-checkpoint-004/) | Seven modified files and seven previously untracked oracle sources. |
| `task25-certificate-fix-worktree` / `task25-certificate-witness-fix` | [`0b47895d6438af5c2d34e281321ea5f1a6cf7ca6`](certificate-source-checkpoint-001/) | Seven modified source/test files. |
| `task25-freshness-worktree` / `task25-freshness-repair` | [`259ef769d3984cf4767b737a726fd8ee8cd1f658`](freshness-source-checkpoint-001/) | Eleven modified files and untracked `REPAIR_DESIGN.md`. |
| `task25-nb-worktree` / `task25-nb-repair` | [`d86df190e40a7f9d029ba8fe21eeb464f7983d25`](nb-source-checkpoint-001/) | Nine modified source/test files. |
| `task25-operations-worktree` / `task25-operations` | [`ab7718c5c42bf53fb390c0c775ba6b7047a0545e`](operations-source-checkpoint-001/) | Twelve previously untracked operations files, including executable `clock.so`. |
| `task25-bounded-kernel-worktree` / `task01-bounded-kernel-preservation` | [`582d2bb7a598d9a6792173aa5a6bf2b0ac47db07`](bounded-source-checkpoint-001/) | Seven modified and three untracked draft source/test files; [branch attachment](bounded-branch-attach-001/) retained separately. |

Each worktree had clean ordinary status at its checkpoint; this excludes ignored
files. In particular, operations' three ignored `__pycache__/*.pyc` were left
in place and excluded. These commits protect the listed source bytes and Git
modes in the shared object store; they do not back up ignored files, runtimes,
raw experiment data or the object store itself, or certify the drafts' behavior.
The failed slice attempt [001](slice-source-checkpoint-001/) remains retained;
the successful attempt is 004. No reset or unrelated cleanup was performed.

At initial inspection, `task25-worktree` had no ordinary status entries, and
`artifacts/task31/task22-integration/worktree` had no ordinary status entries
at HEAD `02f295418a1c6dc89976df9ff5d22bfcea4f012b`. These are point-in-time
observations, not claims about ignored files or future changes.

## Retention and gaps

The independently reviewed [recovery-candidate audit](RECOVERY_CANDIDATES.md)
identifies partial current matches and remaining gaps. It does not establish
complete restoration of the historical roots or authorize TASK32 restart.

- All eight exact `retained_roots` paths in the historical
  `verification.json` were checked individually and are absent now:

  - `/tmp/holyhammer-task31-readiness-20261015/evidence`
  - `/tmp/holyhammer-task31-readiness-20261015/prepared-full279-derived-thin-996086c93-20261020`
  - `/tmp/holyhammer-task31-readiness-20261015/prepared-public-full279-20261020`
  - `/tmp/holyhammer-task32-evidence-20261016`
  - `/tmp/holyhammer-task32-consumer-run-20261017`
  - `/tmp/holyhammer-task32-encoding-rollback-runtime-20261018`
  - `/tmp/task30-pinned-provers`
  - `/tmp/holyhammer-task30-implementation-20261009/src/holyhammer/basedata`

  Absence at these paths does not establish irretrievable loss or rule out
  preserved copies elsewhere; identity and completeness must be checked.
- The old TASK01 inventory's W4, R31, E32, R32 and T7 absolute `/tmp` roots
  are absent. The original source refs survive, but this check did not locate
  replacement copies of their fixed corpus, raw outputs, checkpoint or runtime.
  TASK32 remains paused at its historical epoch; absence of its old state
  must not trigger a replacement or restart.
- The TASK03 handoff's `/tmp/holyhammer-task03-reference` and
  `/tmp/holyhammer-task03-evidence` are absent; the harness directory is also
  absent on current source HEAD. The independently located
  `task03-reference-harness` branch points to `423ba83de`; the fixed semantic
  corpus also exists at `artifacts/task31/reference-refresh/reference-audit-003/inputs/`.
  Verify source and input identities and recover or renew missing runtime/raw
  evidence as required. Existence of a ref or directory alone is not proof of
  runtime, source/input identity or raw-result preservation.
- `/tmp/holyhammer-task04-evidence` exists, but existence is not validation or
  a durable archive. The current `tasks/evidence/TASK_04/contract-v1.json`
  exists and hashes to
  `6ca7588b8266ead959713b946a8aee34a81da6f1c3768adbbe05a98fd2640d04`.
  Preserve the contract; check actual supporting input/receipt completeness and
  integrity before reuse, without relaxing its frozen numerical rules.
- `artifacts/task31/reference-refresh/`,
  `tasks/evidence/TASK_18/reference-refresh-004/ACCEPTANCE.md`, and
  `tasks/evidence/TASK_24/ram-v11/OUTCOME.md` exist. These are presence checks,
  not complete archive, byte-integrity, runtime identity or current-HEAD
  acceptance checks. The earlier receipt comparison is historical only.
- TASK05/06/20 must separately audit the independent prover, translation,
  scheduling, reconstruction, evaluation and public-workflow improvements
  listed in the earlier handoff. The existing current source has its own
  implementations; do not discard it by wholesale branch replacement.

## Checks and disposition

Commands: `git status --short --branch`; `git worktree list --porcelain`;
`git -C .agent-files status --short --branch`; per-worktree status as above;
`git rev-parse origin/develop`; `git merge-base HEAD 003065a55`; a read-only
Python loop over the 20 historical source records invoking
`git rev-parse --verify`; a read-only Python existence check over the eight
historical `retained_roots`; SHA-256 of the two named small JSON files; and
`ls -ld`/`ls -l` for the explicitly named locations. No full retained-tree
scan or bulk copy was performed.

The old complete status cannot be transferred to the current environment.
The user now waives recovery of unavailable historical artifacts as a local
Task31 prerequisite; the missing/incompletely verified locations above remain
loss records, not recovered bytes. Qualify independently specified current
inputs and evidence against the applicable task rules. TASK01 acceptance is
recorded in PROGRESS.md.

## Historical checkpoint integration instructions

The following instructions describe the earlier checkpoint preparation; the
original listed records were later committed as noted in the current
disposition above. Do not treat this historical list as the current status of
every file or as authority to stage unrelated later changes.

This re-audit owns only the temporary nested-repository worktree used to draft
these files. It was created with `--no-checkout`: its Git index reports the
tracked files that were not checked out as staged deletions. **Never run an
unrestricted `git add`, `git commit`, or similar index-wide operation in this
worktree.** The following reviewed task-owned paths are currently untracked in
the nested `.agent-files` repository and require explicit retention/integration;
their presence is not a claim that they are already committed:

- `tasks/handoffs/TASK_01.md`
- `tasks/evidence/TASK_01/CURRENT_REAUDIT.md`
- `tasks/evidence/TASK_01/RECOVERY_CANDIDATES.md`
- `tasks/evidence/TASK_01/indexed-source-checkpoint-001/`
- `tasks/evidence/TASK_01/slice-source-checkpoint-001/`
- `tasks/evidence/TASK_01/slice-source-checkpoint-004/`
- `tasks/evidence/TASK_01/certificate-source-checkpoint-001/`
- `tasks/evidence/TASK_01/freshness-source-checkpoint-001/`
- `tasks/evidence/TASK_01/nb-source-checkpoint-001/`
- `tasks/evidence/TASK_01/operations-source-checkpoint-001/`
- `tasks/evidence/TASK_01/bounded-branch-attach-001/`
- `tasks/evidence/TASK_01/bounded-source-checkpoint-001/`

Independently review the exact file inventory and contents within those
directories, including original-index copies, failure and verification
receipts, before integration. Stage and commit only the explicitly reviewed
files using literal path-limited operations in the nested repository; inspect
the complete staged path set and diff first, and retain partial failures.
Preserve all unrelated existing nested-repository changes. Remove the temporary
draft worktree after its own integration and review; retain all other worktrees.
