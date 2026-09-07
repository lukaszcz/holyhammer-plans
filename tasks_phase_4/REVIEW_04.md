# TASK_04 review

Verdict: **approved**. No actionable correctness, completeness, or
maintainability findings were identified in the reviewed task scope.

Reviewed the complete changes against `09cd5ceb2`, including the untracked
`hhLearnData.sig/.sml`, the `hhLearn` factoring, build dependencies, and
HolyHammer selftests. Read the root AGENTS.md (no nested instructions were
found), TASK_04, HANDOFF_04, the specified plan sections, TASK_03's captured
feature contract, and TASK_05's scope and acceptance criteria. This review
does not mark the task landed or complete in the progress tracker.

## Acceptance assessment

1. **Legacy digest behavior preserved.** Framing, structural tags, type
   and term traversal, hypothesis normalization, SHA-1 input, and inventory
   ordering remain equivalent to the prior implementation. The public
   wrapper still uses ordinary `Term.dest_abs`; context-specific identity
   construction supplies the captured opener separately. Pinned legacy
   empty/assumed-goal digests pass in the focused harness.
2. **Identity distinctions implemented.** Saved identities include the
   qualified name and owner revision; local facts and local goals have
   separate namespaces. Saved statement metadata is retained and checked
   by `fact_id_consistent`. Structural statements encode all assumptions,
   qualified constants, recursive types, free/type-variable spelling, and
   normalized bound positions. Goal scopes visit unused binder types and
   exclude unrelated ambient theories. Tests cover the required hypothesis,
   type, owner, constant-name, alpha-equivalence, and namespace cases.
3. **Exact comparison and extensibility implemented.** Identity comparisons
   use full canonical text. SHA1_V1 bucket matching requires exact text,
   and index validation rejects mismatched digest/canonical pairs. Tests
   exercise both failures. Abstract subjects, revisions, scopes, variants,
   and documents provide concrete identities for TASK_05's records; the
   pure descriptor constructor provides a validated historical revision
   entry point. TASK_05 explicitly extends this same module with records
   and codecs, so their absence here is not an incomplete current task.

## Additional contract checks

- Revisions store an explicit owner and a flat, sorted closure of actual
  revision nodes, with direct-parent edges. The pure constructor rejects
  missing parents/owners, conflicting hashes or edges, unreachable nodes,
  cycles, and invalid ur-theory metadata. Context capture uses that
  constructor. Scope union deduplicates identical shared ancestors and
  rejects conflicting versions or parent metadata for any shared name.
- Saved scope projection retains the actual nodes of the owner closure;
  it does not manufacture ancestor revisions from the owner's hash.
  Goal scope reads only the supplied context's graph and term signature.
- Feature variants include the complete captured binder-preserving input
  text, extractor/mode, subject identity, and normalized witness answers.
  Conflicting answers fail. Documents additionally include the canonical
  feature set and subject scope, so equal structural goals do not collapse
  distinct extraction inputs or results.
- The common encoder and SHA implementation are centralized. New modules
  have signatures and explicit HolyHammer dependency rules. No inference,
  serialization, selector, or HolSmt behavior is changed.

## Validation evidence

Inspected the existing logs rather than repeating expensive successful
builds. The focused log contains passing TASK_04 checks and the remaining
HolyHammer regression suite:

- `/tmp/holyhammer-phase4-task04-selftest.log`
- `/tmp/holyhammer-phase4-task04-upto-parallel.log`, ending with
  `Hol built successfully.`
- `/tmp/holyhammer-phase4-task04-h4pedant.log`, empty as expected for the
  reported successful style check.

Independently reran `git diff --check`; it passed. Standard-kernel coverage
is the current task's executed build evidence. TASK_04 adds shared
HolyHammer code and uses predecessor APIs without changing kernel APIs;
the predecessor's both-kernel validation is not claimed as a new TASK_04
experimental-kernel run. Whole-phase persistence, platform, generator, and
readiness tests remain assigned to their respective later tasks.

No production files were altered and no additional reproduction was
needed. No branches, worktrees, commits, or tracker changes were made.
