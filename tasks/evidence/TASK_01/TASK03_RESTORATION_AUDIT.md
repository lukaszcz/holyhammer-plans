# TASK03 reference-harness restoration audit

Read-only investigation on 2026-11-03. This is a recovery candidate, not a
TASK03 acceptance, an authorization to run a benchmark, or a claim that TASK03
is unblocked. Earlier predecessor and retention requirements still apply.
No source, runtime, fixed input, historical report or reference was changed.

## Source and ref identities

The existing source ref `task03-reference-harness` resolves to
`423ba83deec24678d339011b858a2df9c8415307`. Its tree contains:

```text
src/AI/machine_learning/reference/Holmakefile
src/AI/machine_learning/reference/README.md
src/AI/machine_learning/reference/Reference.sml
src/AI/machine_learning/reference/driver.py
src/AI/machine_learning/reference/selftest.sml
src/AI/machine_learning/reference/test_driver.py
```

The harness pins develop source commit
`cccaa27d7099cbadc886983020cbe745db7793f3`. The current shared local
`origin/develop` resolves to `4412c61b667836afeb6402f6be20b03a771a4692`;
no fetch was performed. The harness source ref recovers these committed files,
not the originally built heap, executables, dependency closure or raw receipts.

The current main source HEAD does not contain the reference directory. A
focused Git comparison between 423ba83de and current main found differences
in `src/AI/machine_learning/mlFeature.sig`, `mlFeature.sml`, and
`mlThmData.sig`; the checked `mlThmData.sml`, `mlNearestNeighbor.sig` and
`mlNearestNeighbor.sml` paths had no diff. This limited comparison does not
prove the remaining dependency closure is identical. Copying only the six
harness files into main would not establish the pinned reference runtime.

`driver.py` `freeze` requires `git rev-parse origin/develop` in its runtime
checkout to equal the historical pin, then checks a list of source bytes
against that pin. An ordinary linked worktree shares the main repository's
remote-tracking refs, so it cannot pass this check while leaving the current
shared `origin/develop` unchanged. Do not move or rewrite the shared ref.

TASK03 also requires pinning the actual available local `origin/develop`, which
is now `4412c61b667836afeb6402f6be20b03a771a4692`. A private historical alias
to cccaa27d can requalify only the **historical harness and source**; it does
not establish compliance with that current TASK03 requirement. Before choosing
which ref governs new work or adapting the harness, TASK02 and the common
contract must reconcile the current local ref with the historical baseline,
frozen contract and source-identical reference obligations. Preserve both
identities and the existing numerical rules; do not silently substitute one.

## Fixed inputs and historical evidence

The TASK03 handoff's original `/tmp/holyhammer-task03-reference` runtime and
`/tmp/holyhammer-task03-evidence` are absent at those paths, as is the TASK30
fixed root `/tmp/holyhammer-task30-streaming-preparation-20261014/.phase4-preflight/final-serial`.
This observation does not prove no copies exist elsewhere. Compact historical
TASK03 reports remain under `.agent-files/tasks/evidence/TASK_03/`; their
presence alone does not reconstitute the missing runtime and raw evidence.

The recovered directory
`.agent-files/artifacts/task31/reference-refresh/predecessor-001/files/tmp/holyhammer-task18-repair-evidence/recovered/files/holyhammer-task13-evidence/fixed-inputs-recovered/`
contains the four names consumed by `driver.py` `fixed_inputs`: `suite.json`,
`theories`, `readiness-goals.tsv`, and `inputs.json`. The separately reviewed
`.agent-files/tasks/evidence/TASK_01/RECOVERY_CANDIDATES.md` documents that the
available suite and inputs metadata are reconstructed and do **not** match
the original sealed bytes. It separately records matched original hashes for
the ordered theory list and readiness-goal rows in
`.agent-files/artifacts/task31/reference-refresh/reference-audit-003/inputs/`.
The latter directory uses `theories.txt` and does not itself supply all four
fixed-root files. Do not call either directory the recovered original sealed
root merely because workload components match.

## Possible historical-source restoration, subject to predecessor gates

1. Preserve main, the source ref and all old evidence. Use a fresh independent
   Git clone/repository, not a linked worktree, with source commit 423ba83de
   and its own reference namespace. Explicitly record a *local historical*
   `refs/remotes/origin/develop` at cccaa27d for the existing driver check; do
   not fetch or alter the shared source repository's remote refs. Alternatively,
   review a driver change to compare the immutable pinned object directly and
   record a new source identity. Neither approach changes the historical pin
   or satisfies the current-ref question described above by itself.
2. Before building, record exact source and dependency identities, the isolated
   Git/ref setup, runtime/toolchain closure, disk and visible cgroup headroom,
   and fixed bounded commands. Allocate the serialized lane; preserve failures.
   Follow the branch README's fresh configure and `bin/build -t
   --seq=tools/sequences/upto-parallel`, then its reference directory Holmake,
   `selftest.exe` and Python driver tests with the declared heap and working
   directory. Do not pipe SML into `bin/hol` for regression testing.
3. Freeze a new outcome-independent fixture plan, exercise separately labelled
   natural and matched arms, independent tie/order/alias/dependency expectations,
   output capture and interrupted/restart behavior. Retain source, fixture,
   runtime/dependency identities and logs under `.agent-files/`, not only `/tmp`.
4. For the full fixed dispatch, declare any reconstructed metadata as a new
   input epoch and run `validate-fixed`; independently verify the 279-theory
   order, goal identities/limits and expected semantics against preserved
   evidence before use. Do not substitute reconstructed metadata for original
   bytes or present a new runtime as the historical runtime. Full-profile
   timing and numerical contract gates remain separate from TASK03 fixtures.

Inspect `.agent-files/tasks/TASK_03_reference_harness.md`, the task index,
the preserved branch README, TASK03 `AUDIT.md` and the recovery-candidate audit
before executing. Historical TASK03/04 test or timing results apply only to
their actual source/runtime/input identities; reuse requires explicit identity
and completeness checks. TASK01's outstanding retention gaps remain unresolved.
