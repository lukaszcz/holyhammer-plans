# TASK_08 review

## Final review verdict

**Approved. No remaining actionable findings.** All five initial findings
and the subsequent exclusion-subset finding are resolved.

`certify_manifest` now retains explicit exclusions for names absent from
the entries and reconstructs automatic exclusions once from current entry
statuses, independently of the requested subset. The new regressions cover
repeated certification of another entry while one remains rejected, and
requesting an absent explicitly excluded name. Both assertions execute and
pass in the final selftest log; the earlier repair regression also passes.

Final TASK_08 acceptance:

1. **Pass:** real fixture metadata and JSON round-trip; raw counts separated
   from certification; explicit exclusions, partial builds, and stable
   exclusion reporting across certification and repair.
2. **Pass:** actionable duplicate resolution and stale-output failures;
   selected physical data revalidation; generated-artifact and parent
   revision agreement; isolated no-heap verification and rejection of
   incompatible preloaded revisions at evaluation boundaries.
3. **Pass:** independent copied generated output, symlink coalescing,
   dependency-first selected loading and captured runtime ordering;
   historical evaluation discovery preserved with selector behavior
   unchanged.

Rechecked the final shared loader, evaluation/build diff, exclusion fix,
regressions, and updated handoff. Implementation stays within the task and
the parent's approved design, reuses the existing loader, and adds no
speculative defensive framework. Required signatures/build dependencies
are present; inference, serialization, and HolSmt are unchanged.

Final evidence inspected: `/tmp/holyhammer-task08-rereview-selftest.log`,
`/tmp/holyhammer-task08-rereview-upto-parallel.log` (STATUS=0) and its
`.log.log` build-output companion (successful build), plus the rereview
pedant and diff-check logs (STATUS=0). No production edits, builds, commits,
branches, worktrees, or agent spawning were performed during review.
Earlier verdicts below are superseded and retained only as review history.

## Rereview after FIXES_08

**Verdict: one remaining P2 issue; changes requested.** Initial findings
1–4 and the obsolete comment are resolved. Finding 5 is only partly fixed.

1. **Recompute automatic exclusions independently of the requested subset.**
   In `certify_manifest`, the new filter removes old exclusions only for
   `names`, then appends rejected entries from *all* `entries'`. Starting
   with rejected A, certifying B retains A's old exclusion and appends A
   again; each subsequent B certification adds another copy. Conversely,
   passing an explicitly excluded name in `names` silently removes its
   reason even though there is no entry to certify. Filter previous
   automatic exclusions by their corresponding manifest entries (or prior
   Rejected statuses), retain explicit exclusions, then append the current
   rejected entries. Extend the recovery test to recertify a different
   subset and include an explicitly excluded requested name.

The selected loader now rehashes/decodes the selected physical data,
requires generated products, redirects `.sig/.sml` through the existing
`Meta.loadPlan` callback, and compares loaded revisions. Fresh no-heap
certification takes an explicit HOL executable. Driver and frozen-manifest
workers share this loader; preloaded incompatible ancestors/targets fail.
The copied fixture includes generated sources and replaces their descriptor
references with nonexistent old paths. Its copied-source mutation test
proves those selected sources are actually used. Post-round-trip data
mutation is rejected, and direct rejection → repair clears that rejection.
Historical raw corpus membership is restored with an outside-src fixture.

Acceptance 1 remains **partial** solely because exclusion reporting can
duplicate/drop reasons as above. Acceptances 2 and 3 **pass**: actionable
duplicate/stale handling, explicit selected closure loading, independent
copied output and symlink cases, stable captured runtime closure/order, and
historical harness discovery are covered. Selector behavior and inference /
serialization rules remain unchanged. The shared-loader approach follows
the parent's narrow design and does not introduce a second loader or
speculative defensive machinery.

Inspected all four final review-fix logs: selftest, upto-parallel, pedant,
and diff-check report STATUS=0; the broad log also reports successful build.
No new build, production edits, commits, branches, or worktrees were made
during this review. The initial review below is retained as history.

## Initial review

Changes requested. Reviewed the implementation against TASK_08, its listed
plan sections, predecessor contracts, both AGENTS files, and the handoff.
Findings below are from the actual loader/data-reader paths, not inferred
from missing tests. No implementation changes, commits, or builds were made.

1. **P1: Certification does not establish that selected physical data was
   loaded; the relocation fixture depends on the original theory outputs.**
   `hhTheoryInventory.sml:285–304` checks only `Theory.hash` after `load`.
   The copied `.ui/.uo` at `selftest.sml:3440` still reference
   `$(HOLDIR)/src/bool/boolTheory.sig/.sml` (likewise the child). The generated
   SML derives its `.dat` from `#(FILE)`, so this test loads the original
   data, not the copied selected `.dat`. `TheoryReader.sml:27–37` records
   the hash supplied by generated SML; it does not recompute the loaded
   file's hash. Thus matching `Theory.hash` is insufficient evidence of
   selected artifact/data agreement. The verifier also ignores its `root`
   argument and uses the running installation. Make certification bind
   the actual artifact/data used to the selected entry. Add a real copied
   generated-output fixture whose theory files are independent of the
   original theory location, and a mismatched actual-data test. Merely
   copying descriptors and comparing a generated hash cannot certify the
   advertised source-free relocation support.

2. **P1: Persisted certification bypasses current artifact validation.**
   `hhEval.sml:2704–2724` reads persisted `Certified` entries and accepts them
   without verification. Rebuild/change the selected theory after writing
   the manifest: evaluation then loads the new artifact under the old
   selected manifest without any loaded-hash check. Explicitly calling
   `certify_manifest` is insufficient for a changed selected copied `.dat`,
   since it never rehashes that file and can still load the original output
   from finding 1. Preserve status for round-trip reporting if useful, but
   revalidate selected current files and revisions before using persisted
   certification for an evaluation. Test write/read, artifact mutation,
   and attempted use/recertification.

3. **P1: Evaluation does not use the selected parent closure or check the
   revision actually loaded.** `hhEval.sml:2740–2741` and `2765–2767` load
   only the target stem, whereas the verifier explicitly loads selected
   ancestors. A selected alternate parent can therefore certify in the
   verifier but evaluation follows the target descriptor's default parent
   path instead. Furthermore `Meta.load` caches by basename
   (`poly-init2.ML:159–166`), so a target already in the driver's/default
   worker heap silently skips the selected target entirely. Load/check the
   selected dependency closure at the actual evaluation boundary and reject
   incompatible preloaded revisions (or arrange suitable isolated loading).
   Cover an alternate selected parent and an already-loaded same-name
   target. This is inventory resolution, not new evaluation chronology.

4. **P2: Raw stdlib discovery broadens the historical evaluation corpus.**
   `hhEval.stdlib_coverage` now uses `raw_coverage`, whose `discovered_dat`
   includes every SRCFILES stem and all of `sigobj`. Previously the corpus
   was SRCFILES entries containing `/src/` plus `.dat` under `root/src`.
   A built example/external theory registered in SRCFILES or sigobj now
   enters `stdlib_theories` through `added_from_dat` even though the old
   `/src/` filter still excludes its SRCFILES name. Keep the shared built
   manifest broad, but preserve the historical evaluation discovery view.
   Extend the existing raw fixture with an output outside `root/src`.

5. **P2: Successful recertification retains the previous rejection.**
   `hhTheoryInventory.sml:381–383` removes prior exclusions only for entries
   which are rejected *now*. After an artifact-load failure is repaired and
   the same manifest is recertified successfully, the old rejection remains
   in `coverage.excluded` while the theory appears in `coverage.certified`.
   Recompute load-failure exclusions for recertified entries while retaining
   explicit user exclusions. Add the rejected → repaired → certified case.

Acceptance verdict:

- **1: Partial.** Real metadata, JSON round-trip, raw/certified distinction,
  explicit omission and partial-build accounting exist, but certification
  and recovered exclusion reporting have the gaps above.
- **2: Partial.** Explicit distinct-path duplicate resolution, physical
  symlink coalescing, missing `.uo`, and selected parent-hash disagreement
  work. Fresh `hol run --poly` and per-target processes are appropriate.
  Actual selected-data freshness and evaluation revision consistency are
  not established.
- **3: Partial.** Runtime capture uses the supplied Context, includes the
  full parent closure, and orders dependencies deterministically. Existing
  discovery tests pass and selector implementations are unchanged. The
  copied fixture does not prove independent relocation, evaluation omits
  selected ancestor loading, and raw corpus membership has changed.

The focused selftest and upto-parallel final2 logs record success. Signature
and build integration are present; no kernel serialization/inference or
HolSmt changes were introduced. The reported checks do not exercise the
counterexamples above. The obsolete source-directory comment at
`hhEval.sml:2745` should also be updated during the loading fix.
