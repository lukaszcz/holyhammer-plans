# TASK_08 review fixes

All five findings in `REVIEW_08.md` and the obsolete worker comment were
addressed. Final Astra review approved all acceptance criteria.
Main commit: `f13ffb8f2`.

1. `hhTheoryInventory.load_selected` is now the single loader for verifier,
   evaluation driver, and worker. It reuses `Meta.loadPlan` and maps generated
   theory `.sig`/`.sml` uses to the selected output stem. Selected data is
   decoded and rehashed before load; loaded hashes are checked afterward.
2. `certify_manifest` takes an explicit `hol` executable and passes the JSON
   manifest to the shared loader under fresh `hol run --poly`.
3. Every evaluation boundary re-certifies current files. Driver and worker
   load the selected dependency closure and reject incompatible preloaded
   revisions. Workers receive a frozen JSON manifest in evaluation scratch.
4. `hhEval.stdlib_coverage` again uses the historical `/src/`-filtered
   `SRCFILES` names plus `.dat` below `root/src`; broad installed discovery
   remains in the shared inventory.
5. Recertification removes an entry's prior automatic rejection before adding
   its current result, while explicit excluded entries remain intact.

The fixture copies `.dat/.sig/.sml/.ui/.uo` for `boolTheory` and child
`coreboolSupportTheory` to a source-free relocated `sigobj`. Copied descriptors
refer to a nonexistent old installation, proving the callback uses copied
generated sources. Tests also cover post-round-trip data mutation and repair,
selected parent source corruption, alternate selected parent revision,
incompatible preloaded names, and an outside-`src` raw output.

Final checks:

- Isolated HolyHammer selftest: `STATUS=0`,
  `/tmp/holyhammer-task08-fixes-selftest-final.log`.
- `bin/build -t --seq=tools/sequences/upto-parallel`: `STATUS=0`,
  `Hol built successfully.`,
  `/tmp/holyhammer-task08-fixes-upto-parallel.log`.
- `tools/h4pedant/h4pedant src/holyhammer`: `STATUS=0`,
  `/tmp/holyhammer-task08-fixes-pedant.log`.
- `git diff --check`: `STATUS=0`,
  `/tmp/holyhammer-task08-fixes-diff-check.log`.

## Astra rereview fix

The remaining exclusion-reconstruction finding is fixed. Certification now
retains prior exclusions only for names absent from the manifest (the explicit
exclusions), then derives automatic exclusions exactly once from current
`Rejected` entry statuses. The requested subset no longer controls this.
Tests cover repeated disjoint/subset certification with another entry rejected
and requesting an absent explicitly excluded name.

Post-fix checks all record `STATUS=0`:

- `/tmp/holyhammer-task08-rereview-selftest.log`
- `/tmp/holyhammer-task08-rereview-upto-parallel.log.log`
  (`Hol built successfully.`; exit status is in the adjacent `.log` file)
- `/tmp/holyhammer-task08-rereview-pedant.log`
- `/tmp/holyhammer-task08-rereview-diff-check.log`
