# TASK_03 — `hhSlice`: slice tables, rotation, `mk_schedule`, budget

## Context

This task is part of Phase 1 of the HolyHammer–Sledgehammer parity
project (parent plan `.agent-files/PLAN_sledgehammer_parity.md`;
phase plan `.agent-files/PLAN_phase_1.md` — read it first).  The
project's ultimate goals are (1) feature parity with Isabelle's
Sledgehammer and (2) a measured performance gate on the standing
whole-stdlib harness.  Phase 1 builds the scheduler core; its gate
is a full-corpus 30 s schedule run beating the Phase 0 portfolio
union (9,507 / 8,050 of 24,721).

Any work done here must be a step toward these goals, but the
ultimate plan goals are **not** acceptance criteria for this task —
only the criteria below are.

## Objective

New pure module `src/holyhammer/hhSlice.sml/.sig` (schedule
construction) plus the initial per-prover slice tables in the
`hhProver` registry configs.  Implements plan §3.3 exactly.  Fully
selftestable without binaries.  The `slice` type stays in
`hhProver`; `hhSlice` consumes the registry.

## Steps

1. Read plan §3.3 (including the budget-formula deviation
   rationale) and the current `hhProver` registry (`slices` hooks,
   today `one_slice`).
2. **Per-prover tables** — replace each config's `one_slice`
   placeholder (FOF only, `type_enc = ""`, `lam_trans = ""`,
   `filter = "knn"`, `slice_size = 1`):
   - vampire: nfacts 96, 512, 32, 1024 (all
     `--mode portfolio --schedule casc`);
   - e: 128 @ `--auto-schedule`, 512 @ `--auto-schedule`,
     32 @ `--auto`, 1024 @ `--auto-schedule`;
   - zipperposition: 128, 512, 32.
   11 slices total.  `z3` contributes no slices (empty table) and
   stays callable via the legacy one-shot path.  Do **not** delete
   the `e-legacy`/`vampire-legacy` registry entries here — that is
   TASK_07.
3. **Global rotation** (hand-written, Vampire-heavy):
   `vampire e zipperposition vampire e vampire zipperposition
   vampire e vampire vampire`.  `schedule_of_provers` behavior as
   in Sledgehammer: filter to requested provers, truncate to
   `slices`, extend by round-robin over requested provers when
   `slices` exceeds the rotation.
4. **`mk_schedule : hh_options -> (prover_config * slice) list`**:
   walk the rotation consuming each prover's table head-first,
   skip provers with exhausted tables, apply overrides
   (`max_facts` caps nfacts; `filter` overrides the slice
   filter), de-duplicate, stop at `slices`.
5. **Budget**: `slice_budget schedule_len options = slice_size *
   timeout / ceil(schedule_len / cores)` — computed from the
   *actual* scheduled length, not the requested count.  This is a
   recorded deviation from `sledgehammer_prover.ML:181` (see plan
   §3.3/§9.4 for rationale); keep a short code comment marking it.
6. Selftests (hermetic): golden schedules for fixture options
   (prover subsets, small `slices`, `max_facts`/`filter`
   overrides), budget arithmetic table, rotation exhaustion,
   dedup.

## Acceptance criteria

- `mk_schedule` and `slice_budget` match §3.3 on the golden
  fixtures; all selftests pass with no binaries present.
- Default options (3 provers, 11 table slices) yield exactly the
  11-slice schedule; with 32 cores every slice gets the full
  timeout.
- `bin/build -t --seq=tools/sequences/upto-parallel` green;
  `tools/h4pedant` clean.

## Dependencies

TASK_01 (`hh_options` type).
