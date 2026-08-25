# TASK_05 — `hhLearn` part 2: curves, mesh, channels, dispatch, cache

Plan §4.3 (curves/mesh, mash leg, mesh filter, exclusion, knn,
context), §4.6, §7; second half of work-breakdown T3 + the
mepo/learn join.
Depends on: TASK_03, TASK_04.  Unblocks: TASK_07.

## Context

This task is one step of Phase 3 of the HolyHammer sledgehammer-parity
project.  Plan: `.agent-files/PLAN_phase_3.md` (read it; section
numbers below refer to it).  Parent plan:
`.agent-files/PLAN_sledgehammer_parity.md` §7.  Ultimate goals of the
whole Phase 3 plan:

- Port Isabelle's premise-selection ensemble into `src/holyhammer/`:
  stature flags (`hhStature`), the MePo relevance filter (`hhMePo`),
  and a learner leg — sparse naive Bayes + the existing kNN, meshed —
  plus the MeSh combination and filter dispatch (`hhLearn`), with
  every Isabelle constant ported verbatim (re-tuning is Phase 8).
- Make `filter` a live per-slice parameter
  (`knn`/`mepo`/`mash`/`mesh`/`none`) wired through
  `hhConfig`/`hhSlice`/`hhSchedule`/`holyHammer`/`hhEval`, with a
  24-slice schedule = the 16 frozen Phase 2 anchor slices + 8 new
  ensemble slices (§4.7).
- Pass the measurement gates (§6): F30 — mesh ≥ each single filter on
  proved and reconstructed counts for both Vampire/96 and E/128 — and
  S30-v5 ≥ Phase 2 S30-v3 (13,198 proved / 11,155 reconstructed),
  with the 16-anchor prefix proved premise- and command-equivalent to
  Phase 2 by a prover-free paired derivation.
- Invariants: zero edits under `src/AI/machine_learning/`; the `knn`
  filter and all 16 anchor slices byte-/premise-equivalent to
  Phase 2; TacticToe's `main_hh_lemmas` contract unchanged; hermetic
  selftests (no prover binaries); `bin/build -t
  --seq=tools/sequences/upto-parallel` green; `tools/h4pedant` clean
  (no tabs, no trailing whitespace, < 80 columns).

Any work done in this task must be a step toward these goals — but
the ultimate plan goals are NOT this task's acceptance criteria.
This task is done when its own Acceptance section holds.

## Read first

- `.agent-files/PLAN_phase_3.md` §2, §4.3, §4.6, §7, §11.
- `.agent-files/research/mash-deep-read.md` (R2) — `mesh_facts`,
  channel weights, kNN leg, dispatch.
- `hhMePo` (TASK_03) and the TASK_04 layer of `hhLearn`;
  `src/AI/machine_learning/mlNearestNeighbor.sml` (`thmknn`,
  `add_thmdep`, `thmknn_wdep`) — READ-ONLY.

## Scope

Complete `hhLearn` per §4.3:

- **Curves**: `steep_weight rank = 0.62^log2(rank+1)`,
  `smooth_weight rank = 1.3^(15.5-0.2·rank) + 15`.
- **`mesh_facts`**: exact port — normalize each channel by the mean
  of its top-N scores, per-fact weighted average,
  unranked-but-known = 0.0, channel `unks` excluded from the
  denominator, `scaled_avg` 1e8.
- **mash leg** (P3-1): `n' = n·51 div 50`, `max_suggs = 2n' + 25`;
  NB ranks and `mlNearestNeighbor.thmknn` ranks (both to
  `max_suggs`, pool-restricted) -> rank lists -> steep-weighted ->
  meshed 0.5/0.5 with empty unks; then
  `find_mash_suggestions`-style channel merge — chained 0.9
  (structurally empty in HOL4; mechanism kept + fixture-tested),
  proximity 0.4 (100 newest pool facts absent from the model),
  learner 0.1 with model-absent facts as unks; then `add_thmdep`
  expansion at `n'`.
- **mesh filter**: `mesh_facts` 0.5/0.5 over the steep-weighted
  FINAL mepo and mash lists (each leg self-contained); mepo
  `unks = []`, mash `unks` = model-absent facts.
- **Induction exclusion** (P3-3): inside `rank` for
  mepo/mash/mesh only — over-request 51/50, drop
  induction-stature facts, cut to n.  `knn`/`none` byte-identical
  to Phase 2.
- **`knn` leg**: delegates to the existing `thmknn_wdep` path
  unchanged (anchor guarantee).
- **Context + dispatch**:

```
type context
val create_context : mlThmData.thmdata -> context
val rank : context -> {filter : string, pool : string list option,
                       goal : goal, n : int} -> string list
```

  context = idf table, NB model, statures (hhStature), MePo pconst
  cache (hhMePo), dep table, pool order.  `pool = NONE` = whole
  context (live path); `SOME l` restricts candidates AND NB/kNN
  scoring.  Cached by ancestry list + current-theory fact count
  (same discipline as `create_thmdata_cache`); staleness affects
  ranking quality only, never soundness.

## Tests (hermetic)

- `mesh_facts` goldens: normalization, unks exclusion, 0.0
  penalty.  Steep/smooth curve values.
- Channel merge with a partial-model fixture (proximity + unknown
  channels live; chained channel mechanism fixture-tested).
- mash-leg end-to-end golden; induction exclusion + 51/50 slack.
- `knn`-leg byte-equality with `thmknn_wdep` output on a fixture.

## Acceptance

1. `rank` dispatches all five filters correctly on fixtures;
   `create_context` caching keyed as specified.
2. `knn`-leg equality selftest passes (anchor guarantee).
3. All new + existing selftests pass hermetically.
4. `bin/build -t --seq=tools/sequences/upto-parallel` green;
   h4pedant clean; no `src/AI/machine_learning` diff.
