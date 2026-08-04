# Phase 1 exit-criteria audit

Date: 2026-08-04.  Source state: HolyHammer runtime commit
`65b773d397ec8b011a183a6ff0b821a17b89cdbb`, with documentation-only
descendant `976e2845cd637a9e24d3e08265f8587666d0c271` used by the final
schedule manifests.  The path-restricted diff is empty for runtime
sources as recorded in `PHASE1_SCHEDULE.md`.

Status: all seven criteria hold.  M and K are complete, the final
post-M build and h4pedant run pass, and Phase 1 is complete.

## 1. Corrected schedule non-regression

Status: met.

The gate uses only the corrected eight-slice, one-wave S30-v2 result.
The original 11-slice S30 result (7,455 proved / 6,536 reconstructed)
and interrupted S10 are explicitly marked `INVALID_FOR_GATE.md`; they
are diagnostic evidence and are not gate rows.

| comparison | proved | reconstructed | result |
|---|---:|---:|---|
| fresh B30-current | 9,554 | 8,085 | reference |
| S30-v2 | 12,531 | 10,797 | +2,977 / +2,712; pass |
| fixed historical B30 | 9,507 | 8,050 | S30 +3,024 / +2,747 |
| fresh B10-current | 8,945 | 7,628 | reference |
| S10-v2 | 11,512 | 9,649 | +2,567 / +2,021; pass |
| fixed historical B10 | 8,886 | 7,575 | S10 +2,626 / +2,074 |

An independent final audit parsed all six corrected journals and found
zero `RunFailure`, `LoadFailure`, or `Error` rows.  The full B30 and B10
journals each contain 74,163 rows (24,721 goals times three conditions),
while S30 and S10 each contain 24,721 cells.  Regrouping the B rows by
goal and recomputing both unions reproduced every count in the table;
counting the S rows directly did the same.  The canonical aggregate
journal digests in `PHASE1_SCHEDULE.md` also reproduce from the current
artifacts.

Every corrected run covers the frozen 253-theory, 24,721-goal corpus.
Every corrected schedule cell records all eight slices.  The manifest
has `slices = cores = 8`, and the selftests named
`eight-core gate gives every S30 slice 30 seconds`,
`eight-core gate gives every S10 slice 10 seconds`, and
`gate anchors are command-equivalent to one-shot B` freeze the budget
and the three baseline anchors.

The corrected supervisor log records the strict order: corrected
preflight, B30-current, S30-v2, its passing 30-second comparison,
B10-current, then S10-v2.  Thus neither 10-second run began before the
S30-v2 pass.

This is an equal-wall-time, unequal-CPU non-regression gate: B makes
three full-time attempts per goal and S makes eight.  The comparison is
valid for scheduler non-regression because the first three schedule
slices preserve all B attempts at full timeout; it is not an equal-CPU
claim.

## 2. Cache hit means no process spawn

Status: met.

The hermetic selftest `scheduler cache hit spawns no processes` warms a
cache, resets `hhProver`'s successful-fork counter, repeats the schedule,
requires all returned slices to be cached, and requires the counter to
remain zero.

Run K independently re-ran the completed S30-v2 `addDB`, `divides`, and
`path` subset (210 cells).  It printed
`TASK12_K_PROVER_SPAWNS=0` after resetting and checking the same internal
counter around `hhEval.run_eval`.  The sorted 229-file journal manifest
was unchanged before/after, with digest
`316e67952f7f9187f7b4d0024589e431627434c99872a2bce3d9fd0a6ada6ca9`.
`run.json` was also unchanged at
`d3938136fd69466ff228297e0d13be468a41fec021f049e519ee8b00fc6eb9ca`.
The replay used the isolated `/tmp/holyhammer-task12-k-state`; a missing
completed cell could not have been hidden by another experiment's cache.
The raw witness log has SHA-256
`d3807adce895b249e8b923c78f8e9b790091b53ab30cec45aeeb34229faa7b20`.

## 3. Early stop and process-group cleanup

Status: met on Linux; macOS remains the recorded portability caveat.

The hermetic tests `runner group kill reaps grandchild`,
`scheduler early stop follows a verified proof`,
`scheduler early stop returns below the slice budget`, and
`scheduler early stop kills laggard process groups` exercise the
forking fixture through the direct POSIX runner and the scheduler.
`scheduler timeout stop reason is reachable` checks the same cleanup on
the deadline path.

Live read-only process checks after the invalid preflight interrupt,
valid TASK_10 runs, TASK_11 stop/restart boundaries, and the final
corrected gate replay found no surviving E, Vampire, or Zipperposition
process.  This supplies the required live spot check in addition to the
deterministic fixture.

Per Phase 1 risk 2, `setpgid` and `K_GROUP` are POSIX and verified on the
Linux measurement host, but group-kill behavior has not been tested on
macOS hardware.  This is a portability caveat, not a silent cross-platform
pass.

## 4. Live options record and legacy option deletion

Status: met.

`hhConfig.hh_params ()` is the single effective options record.  The
selftest `hh_params reports all four provenance layers` checks runtime
set, config, environment, and default provenance.  The test
`effective timeout default is 30` freezes the Phase 1 default, and
`set_timeout updates the runtime option` verifies that the retained
`holyHammer.set_timeout` alias writes the new `timeout` key.

A source-only grep over `src/holyhammer/*.{sml,sig}` returned zero files
for each deleted identifier: `timeout_glob`, `all_atps`,
`premise_selection_flag`, and `parallel_call`.  The same audit also found
zero source files for deleted race state `race_lemmas`, `lemmas_glob`, and
`atp_ref`.

## 5. `main_hh_lemmas` and the TacticToe hook

Status: met.

`holyHammer.main_hh_lemmas` now returns the lemmas from the structured
scheduler suggestion.  `src/tactictoe/src/tacticToe.sml` still imports
that API unchanged.  Selftests
`main_hh_lemmas returns scheduler suggestion lemmas` and
`interactive HolyHammer stops after one verified proof` exercise the
hook and its Phase 1 interactive stopping rule.

## 6. Legacy registry and old race path removed

Status: met.

A source-only grep over `src/holyhammer/*.{sml,sig}` found zero instances
of `e-legacy` and `vampire-legacy`, as well as the old race identifiers
listed under criterion 4.  The registry selftests
`all built-in provers`, `default provers are found and non-legacy`, and
`Z3 stays callable without scheduler slices` freeze the intended final
registry: modern E, Vampire, and Zipperposition schedule entries, with
the separately callable legacy TPTP Z3 path outside scheduling.

## 7. Build, hermetic tests, style, and reports

Status: met.

The required final commands passed on 2026-08-04:

```text
bin/build -t --seq=tools/sequences/upto-parallel
tools/h4pedant/h4pedant -l src/holyhammer
```

The first build attempt exposed one ignored evaluation-worker scratch
file under `src/num/extra_theories/` whose generated lines violated the
pedant width rule.  Removing that reproducible, untracked scratch export
and rerunning the exact command reached `src/holyhammer` and ended with
`Hol built successfully.`  No tracked source was changed by the cleanup.

The build's current `src/holyhammer/selftest.sml` target passes, including
all named tests above without requiring installed external provers.  The
standalone h4pedant command exited zero with no output.  Final source-only
deleted-identifier and live process checks also returned zero matches.
`PHASE1_SCHEDULE.md` and this file are present under
`.agent-files/reports/`.

## Recorded deviations

All three required deviations are retained and do not weaken the gate:

- P1-5 uses in-tree portable SHA-1 for non-adversarial cache keys instead
  of the parent plan's proposed SHA-256.  Run-manifest binary identity
  remains SHA-256.  `cache key is a SHA-1 digest` and the cache-field
  selftests freeze the implementation.
- Slice budgets divide by waves derived from the actual schedule length,
  not the requested count.  This prevents shallow Phase 1 tables from
  starving slices while cores idle; Phase 8 may revisit it when tables
  deepen.  `budget uses full timeout when slices fit on cores` and
  `budget arithmetic uses ceiling batches` freeze the formula.
- P1-3 increments `max_proofs` only after successful reconstruction,
  stricter than Sledgehammer's ATP-success counting.  The tests
  `failed reconstruction does not stop the schedule` and the two
  `scheduler max_proofs` tests freeze this verified-counting behavior.

## Overall result

Pass.  All seven criteria and both auxiliary runs are supported by the
current evidence.  Phase 1 is complete.
