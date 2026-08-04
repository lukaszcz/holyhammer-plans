# TASK_08 — Wiring: `hhProver`/`hhSlice`/`hhSchedule`/`hhConfig`, delete `hhTptp`

## Context

This task is part of Phase 2 of the HolyHammer–Sledgehammer parity
project (parent plan `.agent-files/PLAN_sledgehammer_parity.md`;
phase plan `.agent-files/PLAN_phase_2.md` — read it first).  The
project's ultimate goals are (1) feature parity with Isabelle's
Sledgehammer and (2) a measured performance gate on the standing
whole-stdlib harness.  Phase 2 builds a unified translation core
gated by a full-corpus 16-slice S30-v3 run whose first eight slices
must stay *exactly* the Phase 1 anchors — the legacy FOF path must
remain byte-identical, which is what this wiring task must
guarantee while opening every new `(format, type_enc, lam_trans)`
path.

Any work done here must be a step toward these goals, but the
ultimate plan goals are **not** acceptance criteria for this task —
only the criteria below are.

## Objective

Implement plan §4.6: thread formats through `hhProver`, validate
triples in `hhSlice`, re-key and dispatch in `hhSchedule`, add the
new `hhConfig` keys, delete dead `hhTptp.sml/.sig`, and add the
`README_EXPORT` deprecation note.  Slice-*table* contents change in
TASK_10, not here.

## Steps

1. Read plan §3 (dispatch rule), §4.6, and the current
   `hhProver.sig/sml`, `hhSlice.sml`, `hhSchedule.sml`
   (`export_problems`, `hhSchedule.sml:89-106`), `hhConfig.sml`.
2. **`hhProver`**:
   - `prover_config` gains `supported_formats : string list` and
     `format_args : string -> string list` (per-format extra
     argv).  Populate conservatively: E and Zipperposition
     auto-detect TPTP dialects; Vampire may need `--input_syntax`
     variants.  Exact flags are FIXED from smoke recordings in
     TASK_10 — here, record best-known values with a comment that
     TASK_10 validates them; never guess silently.
   - `mk_command` gains the slice's format string and appends
     `format_args`.
   - `unescape_axiom` extended: accept `thm<digits>.` as a copy of
     `thm.`; result list deduped.  (Check TASK_07's completion
     note — a minimal version may already exist; reconcile.)
   - Registry carries per-prover `mono_instances` overrides
     (E 128, Vampire 256).
3. **`hhSlice`**: slice constructors take the full
   `(format, type_enc, lam_trans)` triple; construction validates
   via `hhTypeEnc.adjust_type_enc` + the prover's
   `supported_formats`; invalid triples are construction-time
   errors.  `same_slice`/dedup unchanged (already compares the
   fields).  Existing table entries keep `("fof","","")`.
4. **`hhSchedule`**: `export_problems` re-keys problems by
   `(format, type_enc, lam_trans, nfacts)`; problem path
   `problems/<format>.<enc>.<lam>.<nfacts>/atp_in` (escape dots as
   needed).  Dispatch rule (plan §3): `format = "fof"` and
   `type_enc = ""` → legacy `hhExportFof.fof_export_pb`,
   byte-identical problems; everything else →
   `hhProblemGen.export_pb`, threading TASK_07's memo handle so
   one call does lambda handling once per `lam_trans`.  Pool,
   budgets, kill, cache, reconstruction queue untouched.
5. **`hhConfig`** new keys (same namespace/validation/provenance
   machinery as Phase 1): `format`, `type_enc`, `lam_trans`
   (schedule-wide overrides, default `""` = per-slice; act like
   `max_facts`/`filter` do); `mono_iters` (default 3);
   `mono_instances` (default 100; per-prover registry override
   wins when the key is unset).  `hh_set` rejects unknown
   vocabulary using `hhTypeEnc`/`hhLamTrans` validators.
6. **Delete `hhTptp.sml/.sig`** (dead, zero callers — verify by
   grep before deleting) and drop from `Holmakefile`.
7. **`README_EXPORT`**: add a deprecation-for-proving note for the
   dataset exporters (`hhExportTf0/Tf1/Th0/Th1/Sexpr` keep serving
   dataset generation; they are not proving-quality).  No other
   change to any `hhExport*`/`hhTranslate`/`hhExportLib` file.
8. Selftests (extend existing suites, hermetic): triple validation
   accept/reject table at slice construction and `hh_set`;
   re-keying (two slices differing only in `lam_trans` get
   distinct problem dirs; two identical triples share one);
   dispatch (legacy triple produces a byte-identical problem file
   vs a pre-change recording); `unescape_axiom` on
   `thm.`/`thm2.`/`thm10.` + dedup; config default/override
   precedence for the five new keys.

## Acceptance criteria

- Legacy guarantee: with the unchanged Phase 1 slice tables, every
  exported problem file is byte-identical to before this task
  (test-asserted), and `git diff` touches none of `hhTranslate`,
  `hhExportLib`, `hhExportFof`, `hhExportTf0/Tf1/Th0/Th1/Sexpr`
  beyond the `README_EXPORT` note.
- New-path dispatch reaches `hhProblemGen.export_pb` for a
  non-legacy triple (test with a fixture slice).
- `hhTptp` deleted with zero remaining references (grep clean).
- Hermetic selftests pass;
  `bin/build -t --seq=tools/sequences/upto-parallel` green;
  `tools/h4pedant` clean.

## Dependencies

TASK_07.
