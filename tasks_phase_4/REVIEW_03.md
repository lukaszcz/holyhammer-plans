# TASK_03 review

Decision: approve. No actionable correctness, completeness, or
maintainability findings in the reviewed change.

Reviewed the complete diff against `7e7b701cf`, including the untracked
`src/AI/machine_learning/feature-snapshot-selftest.sml`, TASK_03 and
HANDOFF_03, the relevant Phase 4 plan sections, root AGENTS.md, and the
TASK_01/02 contracts and implementations. No nested AGENTS.md applies in
the changed source subtree. The explicit instruction to stay in this
checkout takes precedence over the default branching instruction.

## Acceptance assessment

1. **Exact feature semantics: satisfied.** `mlFeature.sml:26` retains
   HolKernel's top-down, left-to-right walk and reverse-preorder output.
   The feature families, term/type set operations, concatenation order,
   assumption/conclusion suffixes, and `term_size > 2000` cutoff remain
   unchanged. Binder opening is explicitly threaded through the walker,
   `atoms_of`, and `zeroed_term`; ordinary entry points supply `dest_abs`.
   In particular, `is_forall` and `is_exists` use `is_binder`, which tests
   `is_abs` without opening the binder. There is no overlooked implicit
   live opener in those tests. The selftest's independent legacy copy
   compares exact canonical strings for actual bound-variable clashes,
   quantifiers, nested binders/closures, types, and cutoff input.

2. **Captured purity and complete witnesses: satisfied.**
   `mlFeature.sml:197` uses the supplied immutable context for every
   namespace query. Its transitive feature path uses term/type inspection
   and the existing pure comparisons, with no live DB reads, context
   restore, or global feature-cache access. All queried true and false
   answers enter the local name-sorted map. `witness_valid_in` compares
   every recorded answer against its supplied context. The opaque result
   is constructed only after features, witness, descriptor, and exact
   fingerprint are complete; failures or interruptions cannot expose a
   partially populated result or leave global witness state behind.
   Tests cover both invalidation directions, unrelated-symbol stability,
   a real feature change when freshening changes, captured stability
   after mutation, and concurrent result/witness/fingerprint equality.

3. **Variant identity and integration: satisfied.**
   `mlFeature.sml:144` onward frames type variables, type constructor
   theory/name/arguments, variable spelling/type, and constant
   theory/name/type. `Term.write_raw` supplies deterministic structure
   and binder spelling under both kernels; the atom callback assigns
   deterministic encounter indices. Assumption order and conclusion
   are separated. Version, kernel, and raw-format tags are explicit.
   The captured descriptor also distinguishes constant and subterm
   modes. Tests distinguish alpha-equivalent differently spelled inputs.
   Both kernel builds and affected AI/TacticToe/HolyHammer tests have
   successful recorded evidence.

## Scope and nonissues

- Empty experimental-kernel witnesses are correct: that kernel's opener
  directly decomposes the binder without membership queries.
- A captured fingerprint identifies input and extraction mode, while
  the witness is separately exposed. Combining these with revisions,
  structural identity, and canonical feature sets in durable records
  belongs to TASK_04/05. Their absence here is not a missing acceptance
  requirement, and the current abstract API supplies the needed inputs.
- The encoder deliberately omits process-local symbol allocation IDs;
  revisions are a separate durable-record responsibility. Its canonical
  text is an exact input representation, not a claimed collision-free
  digest or alpha-normalized identity.
- Poly-only concurrency coverage is explicitly gated in Holmakefile;
  portable semantic tests run through the existing `selftest.sml`.
- No production code, task status, commit, branch, or worktree was
  changed by this review.

## Evidence checked

- `/tmp/holyhammer-phase4-task03-expk.log`: successful kernel/library
  sequence; AI feature/concurrency, TacticToe, and HolyHammer logs all OK;
  final `Hol built successfully`.
- `/tmp/holyhammer-phase4-task03-stdknl.log`: the corresponding successful
  standard-kernel sequence and affected selftests; standard restored last.
- `/tmp/holyhammer-phase4-task03-expk-ai-selftest.log` and
  `/tmp/holyhammer-phase4-task03-expk-snapshot-selftest.log`: strengthened
  focused experimental fixtures passed.
- Current directory AI feature/concurrency logs and HolyHammer selftest
  log agree with the reported standard-kernel results.
- Reviewer independently ran `git diff --check` and
  `tools/h4pedant/h4pedant src/AI/machine_learning`; both passed.

The expensive kernel builds were not repeated during review. This
approval assesses TASK_03, not completion of the later persistence,
platform, or whole-corpus performance work in Phase 4.
