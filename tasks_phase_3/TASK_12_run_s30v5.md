# TASK_12 — Paired S30-v5 sample + K + endurance certificate

Plan §6 (revised S30-v5 and K protocol), decision P3-4; part of
work-breakdown T6.  Depends on: TASK_11.  Unblocks: TASK_13.

## Owner revision (2026-09-05; authoritative)

The original full-corpus S30-v5 run was stopped safely at its next atomic
checkpoint after more than 26 hours.  It is endurance/resume evidence only.
Full-corpus S30-v5 totals were not measured and must not be claimed.  This
revision replaces the former full-corpus count gate; it does not alter the
frozen schedule, tune any parameter, or rewrite historical TASK_10 preflight
and anchor-derivation evidence.

## Context

S30-v5 is exactly the frozen §4.7 schedule: the 16 Phase 2 kNN anchors plus
eight appended ensemble slices, `Sched {24 slices, 24 cores, max_proofs 4,
PerSlice}`, 30 seconds, one 24-core wave per goal.  The Phase 2 S30-v3 journal
is the paired baseline.  TASK_10 A binds the exact canonical goal inventory;
live theorem-database supersets must never enter a fold.

## Scope

- Preserve and certify the stopped run's complete atomic prefix, fixed atom
  order, journals, two exact restart/resume events, initial empty-cache
  envelope, and terminal cleanup.  No partial atom may enter the evidence.
- Before joining outcomes, select exactly 3,000 goals as the lowest bytewise
  `SHA-256(goal_id)` values in the sealed 3,119-goal completed atomic frame.
  Bind the algorithm, frame, order, selected IDs, and journal digests.  The
  selection must inspect no outcome or timing field and must not favor goals
  that finish quickly; inference is limited to the completed frame.
- Compare S30-v5 and Phase 2 S30-v3 per goal on exactly that sample.  Report
  proved and reconstructed paired wins, losses, ties, deltas, rates, and a
  paired binary-difference 95% confidence interval.  Require no statistically
  credible regression and preserve a complete investigation row for every
  sampled Phase 2 success lost by S30-v5.
- Hard-bind the Phase 2 sample to the pre-existing accepted full-journal
  manifest and TASK10 A certificate.  A maintained extraction from that
  source must reproduce the exact sample digest; compensated outcome swaps
  must fail even when all downstream files are coherently resealed.
- Report sampled winner, reconstructed-winner, success, and anchor-exclusive
  counts for each of the eight new slices and aggregate them by filter for
  Phase 8.  Classify anchors and appended slices by each slice's exact full
  schedule key, never by journal-array or completion position; folding must be
  invariant under arbitrary permutations of each goal's slice rows.  Counts
  are slice-attributed and may overlap when several appended slices succeed on
  one anchor-failed goal.  These are sampled contributions, never corpus
  totals.
- Run K on the fixed first 128 goals of the sealed sample hash order. Seed an
  initially empty cache with the exact 24-slice condition. In each fresh HOL
  process explicitly resolve all three prover versions before resetting the
  spawn counter, then run a prime cache-check and, after another reset, a
  replay into a distinct fresh journal root. Both roots must be proved absent
  before the pass and must reject resume. Require all 3,072 slice results in
  each post-reset journal to be cached with exactly zero post-reset prover
  spawns. Snapshot the real canonical cache immediately before the prime pass
  and after replay and require byte identity. Bind the fixed subset, both
  journals, cache manifests, fresh-root proof, producing scripts, and source
  provenance cryptographically.
- Freeze a self-contained verifier.  Verification must fail closed on a
  missing, duplicated, extra, malformed, schedule-divergent, or tampered row;
  run from an unrelated directory without changing evidence.  Atomic
  copy-back, exact resume, nonmutation, tamper, missing-dependency, and tmpfs
  cleanup tests are required.  Retain compact evidence only.
- Independently recompute from sealed journals the exact sample linkage,
  paired outcomes/statistics/intervals, every complete loss row, every new
  slice and filter aggregate, and the K subset/row/schedule/cache
  decomposition.  Do not accept certificate literals in place of a fold.
- Bind each atom certificate to its exact deterministic segment of the
  concatenated endurance journal.  Recompute each segment's expected goal
  set with the real `hhEval.sample_hash`/`goal_partition` semantics from the
  sealed canonical inventory and atom `part`/`parts`; bind the exact retained
  worker row order cryptographically without imposing canonical-inventory
  order.  Require exact set equality with no duplicate, missing, extra, or
  cross-theory row rather than trusting certificate lengths.  Publish each
  atom certificate through an output-local partial file and atomic rename.
  Seal and validate structured terminal
  systemd records, full invocation IDs, times, numeric resources, fixed atom
  order, restart/resume evidence, envelope, last atom, and stop timestamp.
  The causes and statuses of those events were not retained and are unknown;
  no numeric status may be asserted.
- Preserve both exact runtime-state roots in certificates.  Cleanup must
  canonicalize the target, accept only an exact task-owned child under
  `/run/user/<uid>/holyhammer-phase3-task12`, and reject broad targets and
  symlink escapes.  Preserve an exact runner when available; otherwise bind
  a dependency-closed executable equivalent controller and HOL worker with
  explicit derivation, the recorded source commit and explicit allowed-diff
  manifest, hash-checked binaries/heap/runtime/configuration, every target
  theory's `.uo`/`.ui` and associated artifacts, a transitive compiled
  dependency closure, a shuffled-order bounded fixture, and no false exact-bit
  claim.

## Acceptance

1. The 3,000-goal identity-only hash selection and its 3,119-goal atomic frame
   are immutable, replayable, and proved independent of cell outcomes and
   within-atom completion speed.
2. The exact paired S30-v3/S30-v5 results, principled 95% intervals, and gate
   verdict show no statistically credible regression.  Every sampled loss is
   individually retained and investigated; no tuning occurred.
3. Each of the eight new slices has explicit sampled contribution evidence,
   including filter and anchor-exclusive counts.  Exact-full-key
   classification reports appended-slice exclusive P/R as 77/65, 30/29, 4/4,
   19/1, 9/9, 60/51, 5/3, and 42/38; the slice-attributed filter sums are mesh
   130/99, mepo 69/60, and mash 47/41.  A whole-journal slice-order
   permutation produces an identical fold, while wrong, duplicate, and
   missing full keys fail closed.
4. K uses genuinely fresh, fail-if-existing prime and replay roots for exactly
   128 fixed cached goals. Each process retains the three explicit version
   probes before its reset; both post-reset passes observe all 3,072 slice
   results as cached and record exactly zero prover spawns. The real cache is
   bytewise identical immediately before prime and after replay. Exact
   producing scripts, terminal record, fresh-root/non-resume proof, journals,
   subset, cache manifests, and provenance are retained and sealed.
5. The 26+ hour attempt is certified as stopped at an atomic boundary with
   exact restart/resume continuity and endurance evidence, with runtime state
   removed after copy-back.  Restart causes and statuses remain unknown.
6. Reports and certificates state unambiguously that full-corpus S30-v5
   totals were not measured and cannot be claimed.
7. Frozen-verifier, harness, build, focused selftests, style, nonmutation,
   tamper, resume, atomic-copyback, and cleanup checks all pass; no
   superseded bulk, temporary directory, or matching task-owned direct
   `/tmp` entry remains.
8. Atom-segment and structured-terminal provenance, both state-root cleanup
   proofs, destructive-safety negatives, and the replayable runtime bundle
   are cryptographically sealed and independently verified.  Altered target
   theory, dependency, source-state, heap, runtime, or configuration bytes are
   rejected.
9. Maintained extraction, fold, and certification workflows reproduce the
   exact sealed sample and final tree from explicit retained inputs, with no
   deleted staging dependency.
