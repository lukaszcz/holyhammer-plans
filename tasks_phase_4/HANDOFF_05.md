# TASK_05 handoff

Status: complete. Astra approved all acceptance criteria with R1–R6
resolved. Main commit: `108b69319`. See REVIEW_05.md and FIXES_05.md.

## Interfaces and invariants

- `hhLearnData.sig/.sml` now exposes abstract dependency evidence, source
  witnesses, exact fact-variant rows, document records, source proofs,
  observations, activation/compatibility descriptors, evidence sets, and pure
  merged views.
- Kernel dependency evidence retains raw IDs and order, original count,
  completeness, resolved identities, and unresolved IDs. Supplied hammer
  premises have a distinct representation and never fabricate kernel `Dep`
  IDs. Broken evidence can retain unknown resolution state; intact evidence
  requires full coverage.
- Source-proof identity is a framed exact key over owner, document,
  provenance, and original source evidence. Resolution, audit labels,
  admission, and eligibility are excluded. Incomplete proofs project no
  observation. Later completion replaces the projection atomically while
  retaining all distinct witness versions; complete premise sets cannot
  change under the same source key.
- Witness identity includes the dependency-source discriminator. Source-proof
  activation requires an applicable document variant and applicable scopes for
  every known resolved premise in every retained witness. Unresolved raw IDs
  invent no scope. Compatible incomplete sources remain active for later
  replacement; excluded complete versions remain in history.
- Observation identity is document plus sorted unique complete premises.
  Exact retries union all witness/provenance data. Saved-fact metadata is
  checked with a canonical-ID map across fact rows, documents, source owners,
  premises, and witness evidence before any deduplication.
- Evidence-set document references are checked against a local red-black set
  keyed by the full canonical document string. Source proofs and direct
  observations retain explicit, separately tested missing-document rejection.
- Fact records are keyed by exact `(fact_id, feature_variant)` and retain
  alias resolver order, DB class, independent definition/pure-logic flags,
  and human dependency order. Activation checks each row against revision
  closure, extractor, mode, and fresh-name witness answers, independent of
  container packaging. Applicable base rows merge first and ordered delta
  rows shadow only an exact matching row. Inactive records remain in history.
- JSON codec schema `hh-learning-evidence`, version 1, is deterministic and
  shared by base/journal consumers. It retains every variant input, scope DAG,
  feature result, identity canonical text, and SHA1_V1 index. Pure decoding
  reconstructs through validated historical constructors, checks exact object
  shape/counts, canonical identities and indexes, revision DAGs, structural
  term/type framing, and statement-owner closure. Canonical-byte equality
  rejects duplicate/reordered fields, trailing values/comments, and other
  noncanonical input. No live Context, DB, or theory import is used.
- Internal structural decoding requires canonical natural decimals and exact
  frames, strictly sorted unique assumptions, in-range bound-variable indices,
  and bound-variable types matching their binders.
- Every fact row persists a nonnegative captured-inventory ordinal. Candidate
  consumers sort by ordinal and then exact fact/variant identity; per-theory
  base assembly must rebase local ordinals into captured theory order. Exact
  matching delta rows replace the ordinal while preserving aliases.

## Acceptance mapping

1. Selftests round-trip arbitrary quotes, backslashes, newlines, empty strings,
   empty evidence, variants, witnesses, aliases, dependency metadata, source
   proofs, and observations. They reject noncanonical/trailing input,
   unsupported versions, incomplete intact evidence, and inconsistent exact
   identities through constructor and decoder validation.
2. Selftests distinguish broken, genuinely empty, and over-limit evidence;
   preserve resolver alias/source order; keep incomplete proof projections out
   of observations; and verify deterministic incomplete-to-complete replacement
   with eligibility-distinct witnesses retained.
3. Selftests exercise per-variant delta precedence despite unrelated container
   compatibility and retain the inactive variant in history. Exact merges are
   deterministic and incompatible rows never enter the active projection.

## Successful validation

1. Focused HolyHammer harness: `src/holyhammer/../../bin/Holmake selftest.exe`,
   then `selftest.exe` with isolated `HOL4_HAMMER_DIR` and `HOL4_SCRATCH`;
   exit 0. Log: `/tmp/holyhammer-phase4-task05-r6-selftest.log`.
2. Mandatory standard-kernel build:
   `bin/build -t --seq=tools/sequences/upto-parallel`; exit 0 and
   `Hol built successfully`. Log:
   `/tmp/holyhammer-phase4-task05-r6-upto-parallel.log`.
3. `tools/h4pedant/h4pedant src/holyhammer`; exit 0. Log:
   `/tmp/holyhammer-phase4-task05-r6-h4pedant.log`.
4. `git diff --check`; exit 0. Log:
   `/tmp/holyhammer-phase4-task05-r6-diff-check.log`. The checkout remains on
   the standard kernel.
