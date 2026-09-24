# TASK_26 independent review

## Result

Approved after iterative review and fixes. No actionable finding remained,
and the final Linux sanity build passed.

## Findings and resolution

- Replaced a single-cell completion claim with a two-query paired record whose
  identity also binds the following durable transition and checkpoint.
- Required paired queries to share C, D, chronology, manifest, extraction
  environment, schema/hash/model policy, filter, prover, and reconstruction,
  while permitting the intended O, storage, model-state, timing, and outcome
  differences.
- Made the O sentinel independent of D using a withheld source proof whose
  owner and document stay visible, and added ambient evidence excluded solely
  by the permission inventory.
- Replaced permissive v5 row dropping with a strict exact-content reader:
  unsupported schemas, balanced malformed rows, interior tears, and physically
  terminated tears fail; only an unclosed final physical EOF fragment is
  ignored.
- Replaced descriptive store access with opaque read/write capabilities, so
  read-only and disabled views cannot obtain a writer.
- Confirmed TASK27 owns chronological scheduling and TASK28 restart
  orchestration; preserving the Phase 3 runner in TASK26 is required.
