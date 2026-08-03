# TASK_11 — Corrected gate runs B30/S30 and B10/S10

## Context

This task is part of Phase 1 of the HolyHammer–Sledgehammer parity
project (parent plan `.agent-files/PLAN_sledgehammer_parity.md`;
phase plan `.agent-files/PLAN_phase_1.md` — read it first).  The
project's performance gate is a like-for-like non-regression check on
the standing whole-stdlib harness (24,721 goals, 253 theories).

The original TASK_11 protocol requested the 11 effective Phase 1
slices on eight cores.  `hhSlice.slice_budget` consequently divided
the wall budget across `ceil(11 / 8) = 2` waves: nominal S30 slices
received about 15 seconds and nominal S10 slices about 5 seconds,
whereas every Phase 0 B prover received the full 30 or 10 seconds.
The completed original S30 and interrupted original S10 are therefore
scheduler stress/diagnostic evidence only, not gate measurements.
They must be retained under their existing experiment names and
labelled invalid for gate comparison; they must not be overwritten,
completed, or used to warm a corrected gate cache.

A second provenance defect was found during recovery: later workers
resolved E to `/usr/bin/eprover` 3.0.03-DEBUG although the retained
manifest names the preflight's E 3.2.5-ho binary.  Corrected runs must
pin absolute executable paths and verify path, version, and SHA-256 in
the generated header before accepting any cells.

## Objective

Execute a corrected equal-wall-time protocol on the frozen corpus,
chainy regime, shared kNN ranking, reconstruction enabled:

- freshly reproduce the exact B conditions on the same runtime source
  state as S;
- run exactly eight schedule slices on eight cores, so every slice
  receives the full condition timeout;
- preserve exact B E/128, Vampire/96, and Zipperposition/128 anchor
  attempts inside the schedule;
- require non-regression against the fresh current-source-state B union on
  both proved and reconstructed counts.

The comparison remains intentionally unequal in total CPU: B contains
three full-time prover attempts and S contains eight.  It is equal in
wall time and preserves every baseline attempt at its full timeout.

## Frozen protocol

### Corpus and binaries

- Corpus: the TASK_10 frozen ordered 253-theory / 24,721-goal corpus.
- Source: a pinned HOL commit in every manifest.  B and S may name
  different commits only when a recorded source diff proves that the
  intervening commits change documentation alone and leave
  `src/holyhammer/` runtime sources identical.
- Executables are passed as absolute configuration values to every
  foreground and service process:
  - E 3.2.5-ho at `/home/lukasz/.local/bin/eprover`;
  - Vampire 5.0.1 at `/home/lukasz/.local/bin/vampire`;
  - Zipperposition 2.1 at
    `/home/lukasz/.local/bin/zipperposition`.
- Abort before measurement if a probed path/version/hash differs from
  the frozen header.  Never repair a header by copying prover metadata
  from another experiment; only the frozen corpus may be consolidated.

### Baseline conditions

Reproduce these exact `Prover` cells on the gate's runtime-equivalent
source state with fresh, experiment-private cache/state roots:

| run | conditions |
|---|---|
| B30-current | E/KNN128, Vampire/KNN96, Zipperposition/KNN128; 30 s each |
| B10-current | E/KNN128, Vampire/KNN96, Zipperposition/KNN128; 10 s each |

The Phase 0 unions (B30 9,507 proved / 8,050 reconstructed; B10
8,886 / 7,575) remain fixed historical thresholds and are reported
separately.  They do not replace the fresh current-source-state
comparison.

### Schedule conditions

Use `Sched {provers = [e,vampire,zipperposition], slices = 8,
cores = 8, max_proofs = 4}`.  Freeze the resulting order as:

1. Vampire/96 (baseline anchor)
2. E/128 (baseline anchor)
3. Zipperposition/128 (baseline anchor)
4. Vampire/512
5. E/512
6. Vampire/32
7. Zipperposition/512
8. Vampire/1024

This is the deterministic first eight entries of the existing frozen
rotation, not a selection tuned from the invalid full-corpus result.
The three anchors must have the same effective command line and premise
prefix as their B cells.  In particular, do not duplicate options that
the base prover command already supplies (`--auto-schedule` for E and
`--mode portfolio --schedule casc` for Vampire).

With eight slices on eight cores, `ceil(8 / 8) = 1`; every S30 slice
requests 30 seconds and every S10 slice requests 10 seconds.

## Execution steps

1. Stop the unfinished original S10 cleanly and spot-check that its
   cgroup leaves no E, Vampire, or Zipperposition processes.  Preserve
   the original S30/S10 directories as invalid diagnostic artifacts.
2. Amend the slice-table anchor representation as needed and add
   selftests that freeze:
   - the eight identities/order above;
   - schedule length eight and one budget wave;
   - 30/10-second budgets for every slice;
   - effective argv and premise-prefix equivalence of all three anchors
     to their `Prover` conditions.
3. Run the corrected `--sample 500` (about 48 goals) preflight with
   fresh private caches.  Verify the pinned binary triples, all eight
   slices launching in the first wave, requested timeouts, normal
   statuses, parseable journals, report reproduction, bounded load,
   and no orphan processes.  Sample counts are sanity evidence, not a
   tuning input or the full gate.
4. Run full-corpus B30-current.  Use a single isolated baseline
   experiment with 16 concurrent one-shot workers, and the resource bounds
   below.  Generate and validate its fresh three-prover union.
5. Run full-corpus S30-v2 only after B30-current completes.  Compare it
   with both B30-current and the historical B30 threshold.  If S30-v2
   loses to B30-current on either proved or reconstructed counts, stop:
   investigate it as a scheduler regression without tuning slices and
   do not proceed to the 10-second runs.
6. If S30-v2 passes, run B10-current and then non-overlapping S10-v2
   under the same isolation and acceptance rules.
7. Generate reports from the journals and record counts, quantiles,
   stop reasons, slices-run distributions, cache provenance, manifest
   digests, and fresh/historical comparisons in
   `.agent-files/reports/PHASE1_SCHEDULE.md`.

### Resource and recovery bounds

- Corrected schedule: two schedule cells at a time (16 prover cores).
  Four cells approached the 128 GiB hard cap and reduced effective
  throughput through memory pressure; three and then two cells each
  triggered an OOM kill before process recycling was introduced.  One
  cell with a 30-minute recycle interval later reached a 125.7 GiB
  peak.  With the interval reduced to 15 minutes, one cell stayed below
  33 GiB during the validation window, so two cells are the bounded
  operating point under the aggregate `MemoryMax=128G` cap.
- Corrected baseline: 16 one-shot prover cells concurrently.
- Service cgroup: `CPUQuota=3200%`, `MemoryHigh=124G`,
  `MemoryMax=128G`, `MemorySwapMax=0`, `TasksMax=1280`, and
  `KillMode=control-group`.
- Keep resumable worker state under `/run/user/1003`, whose 25 GiB
  tmpfs provides a separate bounded scratch budget.  Tmpfs pages remain
  charged to the same service memory cgroup.  Do not use the nearly
  full root filesystem for prover problem files.
- If root headroom falls below 10 GiB during S10, stop at a journal
  boundary and relocate the active S10 experiment directory and
  supervisor log to the same user tmpfs, leaving workspace symlinks.
  Copy the final manifest, journals, report, and summary back to durable
  storage before accepting the gate.
- The 2026-07-31 S30 `ENOSPC` boundary invalidated four theory journals.
  Quarantine those entire journals and rerun those theories; do not
  salvage rows across the disk-full boundary.  Keep the other 22,120
  individually validated rows.  The completed B30 `pb/` and `out/`
  directories may be discarded because its durable journal, manifest,
  and summary already passed verification.
- Each experiment starts with a fresh isolated cache.  Resume may reuse
  only that same experiment's journal and cache.  B must not warm S,
  S must not warm B, and invalid-run caches must not warm corrected
  runs.
- Run B30, S30, B10, and S10 sequentially; never overlap experiments.
- Use fresh per-theory HOL processes and resumable journals where
  needed to bound heap growth.  Recycle any still-running per-theory
  HOL process after 10 minutes and immediately resume that same theory
  from its journal and private cache.  This does not change any goal,
  condition, prover timeout, or completed cell.  A two-hour interval
  still allowed a theory to OOM before checkpointing, while a
  30-minute interval reached a 125.7 GiB peak under the 128 GiB hard
  cap, and two 15-minute S10 workers later crossed `MemoryHigh=124G`.
  Monitor hourly unless an observed resource threshold requires an
  immediate safety check.

## Acceptance criteria

- The original S30/S10 artifacts are explicitly classified as invalid
  gate evidence; the unfinished original S10 is stopped cleanly.
- Corrected manifests pin their HOL commits, the exact frozen corpus,
  and the actual prover path/version/hash triples used by every worker.
  If literal commit hashes differ, a recorded diff must show that the
  manifests are runtime-equivalent under the source rule above.
- Corrected journals are parseable and contain no `RunFailure`,
  `LoadFailure`, or `Error` records.
- The corrected preflight passes all structural, timeout, load,
  journal, report, and cleanup checks.
- B30-current and S30-v2 complete over all 24,721 goals with parseable,
  reproducible journals; S30-v2 is at least B30-current on both proved
  and reconstructed counts and is also reported against 9,507 / 8,050.
- Only after that pass, B10-current and S10-v2 complete equivalently;
  S10-v2 is at least B10-current on both counts and is also reported
  against 8,886 / 7,575.
- Every corrected schedule cell records exactly the frozen eight slices
  unless it stops after reaching four reconstruction-verified proofs;
  all launched slices record the full 30/10-second requested budget.
- Reports reproduce from journals, and no orphan prover processes are
  observed in stop/restart/final spot checks.

## Dependencies

TASK_10 supplies the frozen corpus and diagnostic preflight evidence,
but its 11-slice/eight-core measurement is not a valid gate preflight.
TASK_11 must run the corrected preflight described above before any new
full-corpus measurement.
