# Phase 0 exit audit

Date: 2026-07-19 UTC

Scope: `PLAN_phase_0.md` section 8, criteria 1-6.  This is an evidence
ledger, not a claim that every independently scheduled Phase 0 task has
landed.  Partial criteria say exactly what is missing.

## Summary

| Criterion | Status | Evidence summary |
|---|---|---|
| 1. Registry-only prover wiring | met | TASK_09 landed; no prover shell scripts remain |
| 2. Pinned prover installation | partial | arm64 Linux verified locally; x86_64 CI pending; macOS unverified |
| 3. C/A/B baseline record | met | C/A/B full-corpus artifacts and finalized report verified |
| 4. Build, selftests, h4pedant | met | required current-tree build and h4pedant both exited 0 |
| 5. No-prover hint | met | hermetic child test checks output and exception text; current build passed |
| 6. HolSmt contract request | unmet | TASK_13 has not been started |

## 1. Registry-driven provers

Status: met.

TASK_09 landed as commit `c8c7588a3` and rewired `holyHammer.sml` through
`hhProver` registry configurations.  The same change deleted
`eprover.sh`, `vampire.sh`, and `z3.sh`.  In the current source,
`config_of` calls `hhProver.lookup`, `available_configs` calls
`hhProver.find_exec`, and `run_atp` executes via `hhProver.run`; no prover
shell command remains in that path.  A current-tree scan found only
`src/holyhammer/provers/.gitignore` and `README`; in particular:

```text
find src/holyhammer/provers -type f -name '*.sh' -print
```

printed nothing.  There are zero shell scripts under that directory.

## 2. `tools/download-provers` platform verification

Status: partial.

arm64 Linux is verified locally on `Linux 6.17.0-1012-aws aarch64`.
The following fresh-destination command exited 0:

```text
tools/download-provers --dest /tmp/holyhammer-phase0-provers
```

It downloaded all three archives, verified their pinned archive SHA-256
values, installed them, and successfully ran each binary's `--version`:

| Prover | Version | Archive SHA-256 | Installed binary SHA-256 |
|---|---|---|---|
| E | 3.2.5-ho | `adc35617f10c74ab8d3d13aacac57a68b9ce2c61b6da9ced5e2e370469b77305` | `3a471eff44535f9ac18f3f80e48fbce7589922d79e493c1baa8545ae449b3ebc` |
| Vampire | 5.0.1 | `2fc419d3ac1eb075b4ceb6ce770242247507afd8c64f897799e479643f4b2c6b` | `765c5aa84bf7333e3ed6e7936a5f44eec832777c00ac0ab5ee3b0aadf65c44de` |
| Zipperposition | 2.1-2 | `98adec94cf87507b6762eca7d9618fcee7d94496c09368c146001c59174874b8` | `a5962fd8f986ec73cdf2ff80ab5aab7758dd4059464a0d55d57fa2200bd7d7f8` |

Immediate re-invocation exited 0 and reported each prover "already
installed; skipping" after rechecking the marker, installed-binary hash,
executable bit, and `--version` probe.

x86_64 Linux is not yet verified.  TASK_12 is still pending and
`.github/workflows/hammer-smoke.yml` does not exist, so there is no CI smoke
job to cite as the standing x86_64 witness.

Both `x86_64-darwin` and `arm64-darwin` rows are pinned in
`tools/download-provers`, including archive checksums for all three provers.
No macOS hardware verification was performed; those rows remain explicitly
unverified.

## 3. Baseline reports

Status: met.

The full-corpus C and A journals, run headers, generated `report.md` files,
and generated `summary.json` files are preserved under
`src/holyhammer/eval/phase0-c/` and `phase0-a/`.  Their checked-in report is
`.agent-files/reports/PHASE0_BASELINE.md`.

The required B sample preflight used `sample = 500` and selected 48 goals.
Each of the six modern 10 s/30 s conditions therefore has exactly 48 cells
(288 total), with no duplicate keys and zero `Error`, `LoadFailure`, or
`RunFailure` SZS statuses.  The unsampled B run header records 24,721 goals,
253 theories, `sample = 1`, commit
`0c83c19fd53195cb621495a1e966eaaa53f08882`, the three modern provers, and
the six required reconstructing conditions.

The full B run exited 0 and produced exactly 148,326 unique cells: 24,721
goals for each of six conditions, with no duplicate `(goal_id, condition)`
keys.  A complete raw audit found zero invalid conditions, missing
reconstruction keys, infrastructure errors, or semantic state violations.
The generated `hhEval-summary-v1` summary contains 229 theory rows, six
condition rows, and the two required `chainy/10s` and `chainy/30s` portfolio
unions; generated `report.md` is present as well.  Exact re-invocation exited
0 without cell output and left the journal manifest unchanged at
`58854983a37a935ed8b83ee3934fc1dffbbdfe611ed2ce2fefa624f882d7dbf7`.

`PHASE0_BASELINE.md` now records C/A/B side by side, all run-header
provenance and deviations, unique contributions, the B-vs-A modernization
delta, interpretation, and the 30 s gate-trajectory seed (9,507 proved / 8,050
reconstructed).  Criterion 3 is therefore met.

## 4. Build, hermetic selftests, and style

Status: met.

TASK_09 recorded the required build and h4pedant checks as passing when the
registry rewiring landed.  After the full B run completed, the required
current-tree build was run on 2026-07-19:

```text
bin/build -t --seq=tools/sequences/upto-parallel
```

It exited 0, rebuilt through `src/holyhammer`, ran the selected selftests, and
ended with `Hol built successfully.`  The current-tree h4pedant command was
then rerun and exited 0 with no findings:

```text
tools/h4pedant/h4pedant -l src/holyhammer
```

The HolyHammer selftest source hermetically covers configuration-file,
environment, `PATH`, and versioned-install discovery; every built-in output
parser and version parser; command construction; runner success, timeout,
missing-binary, and debug-output paths; journal/header/sample/resume logic;
and report aggregation.  The successful final build executes that coverage,
so criterion 4 is met.

## 5. Actionable no-prover hint

Status: met.

`holyHammer.no_prover` prints and raises an error containing:

```text
no prover binary found; run tools/download-provers or put a supported prover binary on PATH
```

The verification is not a source-text-only assertion.  `selftest.exe`
creates a hermetic child with an isolated `HOME`, synthetic `HOLDIR`, and a
`PATH` containing no real provers.  It selects `zipperposition`, captures
both printed output and the raised HOL error, and requires
`tools/download-provers` in both.  The assertion is reported as
`no-prover path prints downloader hint`; the parent fails if that child fails.
The final `bin/build -t --seq=tools/sequences/upto-parallel` run described
above exited 0, so the current-tree hermetic assertion passed.

## 6. HolSmt coordination contract

Status: unmet.

TASK_13 (`TASK_13_holsmt_request.md`) is unstarted.  No C1-C5 request or
pointer exists in this worktree, and no corresponding request was found in
the sibling `smt` worktree.  The missing deliverable is the documentation-only
coordination request in the smt project's intake location plus a local
copy/pointer.  Per TASK_11, this is recorded honestly and does not block
finishing the baseline measurement and report.
