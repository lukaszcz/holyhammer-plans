# TASK_26 handoff — explicit evaluation training views

## Result

TASK26 adds explicit immutable evaluation views, isolated store/cache
capabilities, and a durable paired v5 evaluation journal. The source commit is
`259103fc1`.

## Interfaces and behavior

- `hhEvalView.input` names the exact manifest, evidence, candidate inventory,
  available facts/documents, permitted and withheld observations, revision
  environment, cutoff, source order, episode, condition, and isolated roots.
- Projection activates compatible feature variants before independently
  filtering candidates, IDF documents, and proof observations. Query feature
  extraction is read-only and cannot add an IDF document.
- Opaque store capabilities expose reads for read-only/read-write policies and
  writers only for read-write policy. Cache handles carry the equivalent
  disabled/read-only/read-write policy.
- Canonical digests bind C, D, O, source visibility, ordering, manifest,
  extraction/selection metadata, and compiled-corpus replay scope.
- v5 journal rows bind two distinct matched-condition query records and the
  following durable learning transition. Resume requires exact query and
  transition identities; unsupported or corrupt complete rows are rejected,
  while only a structurally torn physical EOF fragment is ignored.
- Legacy Phase 3 rows remain readable and are explicitly labeled as historical
  ambient-training semantics. The existing Phase 3 codec and runner are
  unchanged; TASK27 consumes the new APIs for chronological scheduling.
- `hhEval.generate_learning_base_for_view` passes the evaluation view's exact
  inventory manifest to the TASK25 generator.

## Validation

`bin/build -t --seq=tools/sequences/upto-parallel` passed on Linux, including
the 660-second HolyHammer selftest. Independent review approved all leakage,
pairing, resume, journal-tail, capability, and task-boundary fixes.
`git diff --check` and `tools/h4pedant/h4pedant src/holyhammer` passed. macOS
persistence testing remains dropped by user decision.
