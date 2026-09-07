# TASK_04 handoff

Status: implementation and required validation complete; ready for Astra review.
No deferred work, commit, branch, worktree, or tracker completion was performed.

## Interfaces and representation

- `hhLearnData.sig/.sml` introduces abstract `theory_revision`,
  `revision_scope`, `fact_id`, `goal_id`, `subject_id`, `feature_variant`,
  and `document_id` values with exact canonical comparators and versioned
  SHA-1 bucket indexes.
- `theory_revision_in` reads only its supplied `Context.t`. Missing/open graph
  revisions fail. `min` is the only empty-hash revision and is encoded with an
  explicit ur-theory tag. Revision identity stores one flat, name-sorted,
  duplicate-free closure table with direct-parent edges and an explicit owner.
- `theory_revision` validates historical descriptor tables for Task05 codecs:
  hashes/parent metadata cannot conflict, all parents must exist, the whole
  table must be reachable from the owner, cycles fail, and `min` must have an
  empty hash and no parents. `theory_revision_descriptors` is the inverse
  projection; no constructor accepts a caller digest.
- Goal scope walks every assumption/conclusion term and every recursive type
  argument, including unused abstraction binder types. It batches actual owner
  and ancestor capture and never adds the ambient current theory merely because
  it is current.
- Saved identity is qualified name plus owner revision; exact statement text is
  retained as validation metadata. Local fact and goal identities use disjoint
  versioned namespaces, the full normalized assumption set/conclusion, and the
  relevant revision scope. Dependency numbers are absent from identity.
- Feature variants contain subject identity, extractor/mode descriptor, exact
  captured input fingerprint, and canonicalized extraction witness. Documents
  additionally contain source scope and the sorted unique canonical feature
  result. Conflicting witness answers fail.
- `indexed_exact_match` demonstrates bucket semantics: digest equality is
  insufficient without canonical equality. `valid_index SHA1_V1` rejects
  inconsistent digest/canonical pairs.
- The former framed structural encoder is centralized in `hhLearnData`.
  `hhLearn.structural_goal_sha1`, its schema value, and inventory digest now
  delegate to it without duplicate framing/SHA code.

## Acceptance evidence

`src/holyhammer/selftest.sml` covers pinned legacy empty/assumed goal digests,
assumption set ordering/deduplication, hypothesis and type differences,
alpha-equivalent structural goals with binder-distinct feature documents,
saved/local namespaces, qualified owners, inconsistent saved statement
metadata, canonical feature results, conflicting witnesses, deliberate equal
digest/different-canonical buckets, and index validation. Revision fixtures
cover parent-only changes, same owner revision changes, mixed-revision rejection,
shared-ancestor deduplication, exact exclusion of unrelated ambient theories,
and unused binder-type scope. A restored-context fixture uses constants with
the same basename and exact type from two different theory owners.

## Successful validation

1. HolyHammer focused harness:
   `src/holyhammer/../../bin/Holmake selftest.exe`, followed by `selftest.exe`
   with isolated `HOL4_HAMMER_DIR`/`HOL4_SCRATCH`; exit 0.
   Log: `/tmp/holyhammer-phase4-task04-selftest.log`.
2. Mandatory standard-kernel build:
   `bin/build -t --seq=tools/sequences/upto-parallel`; exit 0 and
   `Hol built successfully`.
   Log: `/tmp/holyhammer-phase4-task04-upto-parallel.log`.
3. `tools/h4pedant/h4pedant src/holyhammer`; exit 0.
   Log: `/tmp/holyhammer-phase4-task04-h4pedant.log`.
4. `git diff --check`; exit 0. The checkout remains on the standard kernel.
