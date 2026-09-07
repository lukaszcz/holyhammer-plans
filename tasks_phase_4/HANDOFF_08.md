# TASK_08 handoff

Implemented `hhTheoryInventory.sig/.sml` and made `hhEval` consume its shared
built-theory manifest. Complete; Astra approved all acceptance criteria.
Main commit: `f13ffb8f2`.

## Interfaces and design

- `raw_coverage` and the retained `hhEval.corpus_coverage` report raw
  `SRCFILES`/`.dat` discovery only. `build_manifest`, `certify_manifest`, and
  `certified_names` separately report validated coverage, exclusions, and
  partial builds.
- Manifest entries contain the exact selected source stem (when known), load
  stem, physical `.dat`, SHA-1 revision, direct parents, ordered parent
  closure, and loadability. JSON v1 read/write round-trips these fields.
- Discovery starts from `SRCFILES` built stems and `sigobj`, reconciles them
  with source-tree `.dat` outputs, and reads selected physical `.dat` streams
  directly. Symlink aliases coalesce by physical path. Distinct same-name
  outputs require an explicit `(theory, .dat path)` resolution; exclusions are
  applied before that resolution.
- Parent hashes must match the selected closure. Certification launches one
  fresh `bin/hol run --poly` process per target, loads selected ancestors in
  dependency order followed by the target, and checks every loaded
  `Theory.hash`. Failure records the subprocess diagnostic. No verifier shares
  incompatible same-name theories.
- `capture_runtime` reads one explicit `Context.t`, includes the requested
  parent closure, records sealed hashes or an honest open current theory, and
  returns deterministic dependency-first order with name tie breaks.
- `hhEval` keeps historical raw corpus selection and selector behavior. Actual
  evaluation resolves and certifies its selected manifest entry, loads its
  absolute intended stem without changing the live directory, and writes
  worker scripts under evaluation scratch. `HOL4_THEORY_INVENTORY` supplies an
  explicit persisted resolution manifest.

## Acceptance fixtures

`selftest.sml` copies real `boolTheory` and child `coreboolSupportTheory`
artifacts into a relocated source-free `sigobj`. It checks raw versus
certified/partial coverage, reasoned exclusion, JSON round-trip, parent closure
and order, fresh-process certification, a coalesced symlink alias, mandatory
resolution of a distinct duplicate, a selected child with an altered parent
hash, and a missing compile artifact. Runtime tests check stable full-closure
ordering, an open theory, and unchanged reads from an older explicit snapshot
after live theory mutation. Existing mock discovery remains explicitly raw;
its worker-script test uses a fixture manifest.

## Final validation

- `../../bin/Holmake selftest.exe` followed by isolated `selftest.exe` with
  fresh `HOL4_HAMMER_DIR` and `HOL4_SCRATCH`: status 0,
  `/tmp/holyhammer-task08-focused-final2.log`.
- `bin/build -t --seq=tools/sequences/upto-parallel`: status 0 and
  `Hol built successfully.`,
  `/tmp/holyhammer-task08-upto-parallel-final2.log`.
- `tools/h4pedant/h4pedant src/holyhammer`: status 0,
  `/tmp/holyhammer-task08-pedant-final.log`.
- `git diff --check`: status 0,
  `/tmp/holyhammer-task08-diff-check-final.log`.

The final broad build follows removal of two dead legacy directory-resolver
definitions from `hhEval`; its own HolyHammer `selftest.log` passed. An earlier
broad run also passed before that cleanup. No blockers remain for review.

## Astra review fixes

All findings in `REVIEW_08.md` are fixed; `FIXES_08.md` has the detailed map.
`load_selected` is now the single verifier/driver/worker path. It rehashes and
decodes selected data, validates parents and generated products, rejects
incompatible preloaded revisions, and uses `Meta.loadPlan` to redirect theory
`.sig/.sml` uses to the selected output. Certification takes an explicit HOL
executable and runs this loader under `hol run --poly`. Evaluation always
recertifies; workers consume a frozen JSON manifest. Historical stdlib raw
membership is restored, and repaired load failures clear automatic exclusions.

The expanded real fixture copies all five generated artifacts for bool and its
child, makes descriptor source paths unavailable, and tests selected parent
loading, post-round-trip mutation/repair, alternate ancestor and preloaded-name
conflicts, plus outside-`src` raw discovery. Final review-fix logs all record
`STATUS=0`: `/tmp/holyhammer-task08-fixes-selftest-final.log`,
`/tmp/holyhammer-task08-fixes-upto-parallel.log`,
`/tmp/holyhammer-task08-fixes-pedant.log`, and
`/tmp/holyhammer-task08-fixes-diff-check.log`.

The final Astra rereview finding is fixed: certification preserves explicit
exclusions by manifest absence and recomputes automatic exclusions only from
current entry statuses. Repeated disjoint certification cannot duplicate a
rejection, and requesting an absent excluded name retains its reason. Final
post-fix logs are `/tmp/holyhammer-task08-rereview-selftest.log`,
`/tmp/holyhammer-task08-rereview-upto-parallel.log.log`,
`/tmp/holyhammer-task08-rereview-pedant.log`, and
`/tmp/holyhammer-task08-rereview-diff-check.log`; all status records are zero.
