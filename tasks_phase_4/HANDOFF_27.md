# TASK_27 handoff — deterministic chronological evaluation

## Result

TASK27 adds a sealed, outcome-independent held-out suite and paired static/
incremental chronological runner. The source commit is `28cd8767a`.

## Interfaces and behavior

- `hhEvalChronology` seals certified inventory evidence into a topological
  theory/goal manifest, selects up to eight qualifying theories and 128 goals
  per theory by fixed digests, and hashes complete update streams and measured
  subsets.
- Every selected theory runs in an independent episode. Imported ancestors
  form the initial view; all local predecessors arrive in source order. Static
  and incremental conditions share candidates, documents, self-priors, and
  profiles, while only incremental releases eligible local human proofs after
  both queries.
- Fixed profiles cover MaSh/Mesh with E/128 and Vampire/96, deterministic
  MePo/kNN controls, and a bounded ordinary schedule sample at 30 seconds.
- The production adapter validates the full certified inventory, theory and
  parent revisions, active evidence, theorem identities, extraction context,
  isolated capabilities, and every store/journal before creating output.
- Ranking, problem export, and reconstruction use captured theorem values and
  context-derived stature metadata. Premise resolution is total; missing or
  rebound names fail instead of falling back to ambient database state.
- Selector parity uses explicit `listTheory.APPEND` and
  `listTheory.list_induction` metadata, covering simp and datatype induction
  without ambient theorem discovery.
- Captured string features are hashed into the same sorted, deduplicated
  integer set used by ordinary goal extraction.
- Hermetic synthetic theories use local fact identities, so their sealed
  resolver names are authoritative in both candidate and allowed views.
- Hermetic schedule samples emit complete schedule journal metadata, including
  an exhausted stop reason and total time.
- Incremental transitions commit to the isolated learning store before paired
  v5 journal rows are appended. Recovery and restart orchestration remain the
  TASK28 boundary.

## Validation

`bin/build -t --seq=tools/sequences/upto-parallel` passed on Linux, including
the HolyHammer selftest. `git diff --check` and
`tools/h4pedant/h4pedant src/holyhammer` passed. Independent review approved
the final production adapter, isolation, chronology, captured-ranking parity,
exact premise resolution, fresh-journal checks, and synthetic resolver
identities. macOS persistence testing remains dropped by user decision.
