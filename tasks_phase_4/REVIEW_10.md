# TASK_10 independent review

Final verdict: **approved after rereview**. All TASK_10 acceptance criteria
are met; R1, R2, and R3 are resolved, with no remaining actionable findings.

Initial verdict (historical): **changes required**. Reviewed implementation against
`460b66e9d`, including both new fixture scripts, TASK_10 and its prerequisite
contracts, the requested plan sections, and both applicable AGENTS.md files.
No source changes, branches, commits, or subagents were created by review.

## Initial actionable findings (historical; all resolved)

### R1 — Check statement metadata in resolved kernel dependencies (P1)

`src/holyhammer/hhLearnBase.sml:577` and `:796` compare captured and
persisted resolved dependencies using only `fact_id_equal`. Saved identity
contains qualified name and revision, deliberately excluding statement
metadata (`hhLearnData.sml:474–504`). Consequently an incompatible saved
premise statement can pass both base validation and delta witness sanitation.
`merge_evidence` subsequently checks metadata across all records before
activation (`hhLearnData.sml:1183`) and raises instead of preserving the valid
base and rejecting/falling back for the incompatible evidence.

Concrete regression construction: take a real kernel source proof with a
resolved premise distinct from its owner; reconstruct that premise with
`saved_fact_id_in` using the same owner/name/context but a different statement.
Keep its raw dependency ID, source document, and other witness fields. A delta
containing just the document and this source proof is internally valid. When
the requested base contains the current premise row, loading currently accepts
the witness and then fails the cross-record statement check. The same changed
resolved premise in a separately encoded base row can pass the row-local
codec and reader validation; recomputing its artifact and manifest digests
must not convert it into an applicable base hit.

Minimal correction: require both `fact_id_equal` and `fact_id_consistent` for
each resolved pair in both paths, preferably with one shared comparison.
Reject only the bad delta witness; a bad base theory must fall back. Add
regressions showing valid base evidence survives and no merge exception occurs.
This is required compatibility validation, not additional defensive hardening.

### R2 — Require captured freshness for supplied/observed premises (P2)

`hhLearnBase.sml:734–736` (`admissible_id`) and `:850–856`
(`observation_ok`) accept a saved premise whenever `row_for_id` finds an exact
identity and statement. That lookup does not check `uptodate_thm_in`.
Therefore a theorem still present in the captured DB but stale in its captured
signature/axiom registry remains an active supplied-premise source witness or
direct observation. The kernel-dependency index and returned resolver already
reject that same theorem. This violates the required admissible-premise
activation contract and can retain training evidence for an unavailable proof.
The model checks persisted admitted/eligible flags and premise membership in C
(`hhLearn.sml:697–710`, `:1072–1086`), not theorem freshness. Live fallback
retains full DB fact rows, including stale rows, so constructing C from those
returned facts permits this observation to train; constructing C only from
the resolver would suppress it later. V only governs ranking/export. This
finding concerns returned active premise admission, not retaining anonymous D
or preserving incomplete/ineligible historical source evidence.

A real stale DB fixture already exists at `selftest.sml:7047–7055`: instantiate
a theorem with a temporary type, delete that type, and bind the stale value
into a saved theory. Construct an anonymous document with that captured saved
ID as a supplied premise; its source proof/direct observation currently passes
sanitation despite `uptodate_thm_in` being false and the resolver omitting it.

Minimal correction: share a saved-premise admission predicate requiring the
existing exact lookup plus captured theorem freshness, and use it in both
paths. Preserve the existing treatment of anonymous documents/local owners
and proof owners outside C. Test stale supplied and direct-observation premises
without discarding unrelated valid witnesses/documents.

### R3 — Enforce read-only permissions throughout the installation fixture (P2)

`selftest.sml:7721–7740` removes write permission only from the relocated root.
The manifest, nested artifact directories, and artifact files remain writable.
The missing-base fallback uses a separate ordinary writable temporary path.
Thus this test does not exercise the required read-only installation contract
for artifact access or fallback, despite its name and the handoff claim.
Byte comparisons do usefully detect changed content, and relocation is real.

Minimal correction: make generated files and every containing directory
read-only, assert effective write access is denied, and run both a matching
hit and a missing/stale-theory fallback in that protected tree. Retain byte
and original-path-absence assertions; restore fixture permissions for cleanup.
No production permission probes or new abstraction are needed.

## Initial acceptance verdicts (historical)

1. **Not yet accepted:** valid matching base parity, zero extraction by the
   hit path, stale owner/parent, and changed feature witness are covered and
   pass. R1 leaves exact dependency compatibility incomplete.
2. **Not yet accepted:** missing, corrupt, unsupported-schema, mixed-validity,
   and incompatible feature-input delta cases pass. R1 can let an incompatible
   delta abort a valid load; R2 leaves premise admission incomplete.
3. **Implementation inspection supports relocation/no writes/no auto-load;
   test acceptance incomplete:** relocation and the compiled-but-unimported
   stored-theory sentinel pass. R3 must make read-only coverage effective.

The feature-input helper reuses existing framing without extraction; expected
mode/extractor comes from the reader; all theorem references come from the
captured context; requested theories retain captured ordering and rebased
ordinals; anonymous D/O and proof owners outside C are represented. Resolver
construction reuses ordered captured IDs. No later-task cache/service scope,
selector retuning, inference changes, or HolSmt changes were introduced.

## Initial validation evidence and limits (historical)

Inspected `/tmp/task10-final-broad.log`: the mandatory
`bin/build -t --seq=tools/sequences/upto-parallel` completed successfully,
including the AI feature snapshot and ML harnesses, and the actual HolyHammer
selftest in 373 seconds. Inspected the preserved actual HH log
`/tmp/task10-final-broad-holyhammer-selftest.log`; all new loading assertions
passed. The final focused log predates the last resolver/test-dispatch/style
refinements; the broad run covers final sources. Final h4pedant log is empty
with success reported in the handoff; reviewer reran `git diff --check`
successfully. No claim of experimental-kernel or other-platform validation
is made for this task; no kernel API changed. The new suite runs only in the
normal parent harness, as requested. The regressions above were established
by source/data-contract tracing, not claimed as executed repros.

The initial review required all three findings to be fixed and rereviewed
before completion. The following rereview closes that requirement.


## Final rereview and resolved findings

Independently rereviewed the complete final source diff against `460b66e9d`
and both new fixture scripts, after reading FIXES_10, updated HANDOFF_10,
the prerequisite contracts, applicable plan sections, and both AGENTS.md
symlinks and their contents. No source edits, branches, worktrees, commits,
or subagents were created during rereview. Only this review record changed.

- **R1 resolved:** `hhLearnBase.sml:518` defines `exact_fact_ids` using both
  canonical identity and statement consistency. Both base validation at
  line 580 and delta kernel-resolution validation at line 802 use it.
  An incompatible base dependency now produces theory-local fallback;
  an incompatible delta witness is removed before the cross-record merge.
  The regressions construct internally valid records with unchanged saved
  identity but altered statement; the base artifact has recomputed completion
  and manifest digests. Both final regression assertions pass. Existing base
  witnesses remain available because sanitation changes only supplied delta
  records and rejects witnesses individually.
- **R2 resolved:** `admitted_saved_id` at line 708 requires the exact captured
  row lookup plus `Theory.uptodate_thm_in context`. Supplied premises at line
  741 and direct observation premises at line 856 share it. The stale-type
  regression exercises both paths and checks that the valid anonymous
  document and observation survive. Local source owners retain their existing
  admission path; saved owners outside C remain represented through the
  captured closure. Full premise membership in C still governs model O
  eligibility; V remains the separate ranking/export restriction.
- **R3 resolved:** the relocated fixture recursively sets every file to 0400
  and every directory to 0500, checks effective write denial on every entry,
  and runs a matching hit, missing-theory fallback, and changed-witness
  fallback against that same protected root. Manifest/artifact byte equality
  and original-path absence remain asserted. Permissions are restored for
  cleanup. The final standard-kernel execution passes this assertion.

## Final acceptance verdicts

1. **Accepted:** a matching base equals live canonical features/dependencies
   and performs zero feature extraction. The hit path uses only input framing
   and witness validation. Stale owner/parent, changed witness, incompatible
   dependency statement, and incomplete inventory force captured fallback.
2. **Accepted:** missing, corrupt, unsupported-schema, and mixed-validity
   inputs preserve correct per-theory results. Incompatible delta variants
   cannot shadow the base; stale premises and inconsistent dependency
   statements cannot enter active delta evidence or abort the valid merge.
3. **Accepted:** effective read-only relocated data supports both hits and
   fallback without writes. The compiled-but-unlinked stored-theory fixture
   remains absent from the logical context and contributes no candidates.

The final implementation retains captured resolver values/order, per-theory
counters and explicit miss reasons, and Task 05 merge semantics. The shared
feature helper preserves existing framing and extraction behavior. No
correctness, completeness, maintainability, or scope regression was found.
Later-task caches/services, selector tuning, inference, serialization rules,
and HolSmt remain outside this change.

## Final validation evidence

Inspected `/tmp/task10-fixes-final-broad.log`: the mandatory
`bin/build -t --seq=tools/sequences/upto-parallel` finishes with
`Hol built successfully.` and the actual HolyHammer harness reports **419s,
OK**. Inspected `/tmp/task10-fixes-final-holyhammer-selftest.log`: all Task 10
assertions, including all review regressions, pass; the final runtime
inventory test also completes. Final source modification times precede this
build. FIXES_10 records terminal status 0 for the broad run, h4pedant, and
whitespace check. Final pedant and diff-check logs are empty. Rereview also
reran `git diff --check` successfully.

This approval covers the final tested standard-kernel implementation. It
makes no new experimental-kernel or other-platform validation claim; this
task changes no kernel API. Parent owns PROGRESS and both landing commits.
