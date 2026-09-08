# Task17 review fixes

All eight findings in REVIEW_17 are valid; fixes are in progress. The parent
checked the source and independent public/replacement/fence evidence before
dispatch. Task17 remains incomplete.

- R1: certify actual captured context and foreground namespace freshness.
- R2: validate actual constant/type freshness for promotion and anonymous goals.
- R3: retain and expose complete anonymous inputs with an exact transition.
- R4: record verified completed exports in Theory-owned captured state.
- R5: replace process-rooted scan history with snapshot-owned capture memos.
- R6: reuse indexed alias groups instead of scanning the DB for each binding.
- R7: replace non-observing checks and add the missing lifecycle regressions.
- R8: share promotion comparison/encoding.

Also remove the unnecessary dependency fallback noted by the reviewer.
The missed-event fence already passes. No broken-dependency or cancellation
finding was established; no speculative checks are requested for those leads.

## Parent integration finding during fixes

The `upto-hol` refresh succeeded but cleared `sigobj` first (see the first
five lines of `/tmp/task17-fix-upto-hol.log`). It does not rebuild/upload the
AI directories. `sigobj/mlFeature.uo` and `.sig` are now absent, although
`src/AI/machine_learning/.hol/objs/mlFeature.uo` exists. This explains the
focused loader's undeclared `mlFeature`; the temporary dependency rule alone
cannot repair missing exports. Refresh the complete compile-only dependency
sequence with `bin/build --seq=tools/sequences/upto-parallel` **without `-t`**
(or equivalent affected AI uploads), then regenerate the HH/focused loaders.
This necessary compile-only refresh is authorized. It is not the later
parent-owned acceptance gate. Do not overlap it with tests or source edits,
and do not patch production dependencies merely to mask absent `sigobj` data.

## Parent architecture clarification: namespace memory and kernel safety

Do **not** use `RunCall.unsafeCast` from a Poly/ML code value to `Thm.thm`
after `smlExecute.is_thm_value`: that classifier only checks the printed
base type name `thm` (`smlExecute.sml:70–77`) and accepts an unrelated
`Other.thm` datatype. The old `mlThmData.unsafe_namespace_thms` still performs
a real compiler type check when obtaining values; its name does not mean a
runtime cast is safe. Preserve that type check.

Retain compact actual `Thm.thm` values in the stamp, not Poly/ML namespace
descriptors. The parent's earlier preference for a lookup-string-free stamp
was stronger than the plan and is relaxed: **typed lookup-string evaluation
on the foreground owner is allowed**. Only workers are forbidden to perform
it. Reuse the existing typed foreground namespace getter, or an equivalently
type-checked extraction against captured entries. Do not add a cache framework
or cast-based type validation. Add an unrelated datatype also named `thm` to
the namespace regression and prove it is excluded without being interpreted
as a kernel theorem. This is a correctness requirement, not a defensive check.

## Interrupted first fix pass

Sol CLI66094 was interrupted by the parent after
`/tmp/task17-fix-focused-run-final.log` exhausted memory even at 16GiB.
It reached terminal exit1 after the verified CLI alone received SIGINT;
the failed focused test had already exited. The latest compile-only runtime
refresh succeeded (`/tmp/task17-fix-upto-holyhammer-final.log`). The patch
is incomplete: unsafe namespace conversion remains, and no final handoff
or acceptance claim from this fix pass is valid. Independent Astra review
will assess all remaining issues before the next bounded Sol fix pass.

## Parent disposition after Astra rereview

Astra CLI26530 completed exit0; source remains rejected. Parent validated
all R9–R15 against the source and E2 evidence: each is valid. R2/R3/R8 source
changes and dependency-catch cleanup are retained; R1/R4/R5/R7 still need the
listed fixes and final execution. Every R7 coverage item is required: exact
old-to-destination ID pairs, exact anonymous destination IDs, two local goals
with full hypotheses recovery, fully resolvable transition, no-op namespace,
unrelated-thm exclusion, first-binding dependency authority, and receipt
race/load cases. R5 requires observable token/source reclamation with positive
retention controls. R12–R15 require generated instrumentation, parent-only
lifecycle setup, ordinary-heap-compatible tests, and removal of the temp file.

Architecture: bind receipts to the actual scrubbed segment and one coherent
metadata capture; reuse captured parents/types/constants across outputs. A
narrow read-only Context.gen_update metadata capture uses existing readers
and introduces no new kernel primitive, I/O or nested mutation under that
mutex. Publish only when actual serialized roots match current roots; graph
changes invalidate the live receipt while retained old snapshots remain valid.
Do not add an export failure. Full choices are recorded in
`/tmp/holyhammer-phase4-task17-next-fix-design.md` for dispatch.

The specific receipt-closure history leak lead is disproven by E2's positive
control and release check; no fix is requested for it. No cancellation or
dependency-empty-list issue was established. Parent additionally identified
append-based quadratic construction within a large alias group: finalize
reverse-accumulated lists once per index key while preserving exact ordering
and first authority. This is a local indexing fix, not a new framework.

Parent style/contract correction: `fill_token` is private and called once
by the rescan that owns its fresh token. Its already-filled exception is a
purely defensive new check. Remove that branch and directly fill the memo,
retaining the one-owner architecture and observable ownership tests.

Parent evidence correction during second fix pass: the compile refresh DID
run successfully. The actual first command redirected to
`/tmp/task17-final-compile-only.log` and exited0 in 215208ms (Sol log entries
107394 and123863). Progress text named `/tmp/task17-final-compile.log`, and a
later check instead looked for `/tmp/task17-compile-upto-parallel.log`; neither
was the first command's path. A subsequent cached repeat under the latter
path also exited0 in4887ms. Both successful logs exist. Do not report that
the first refresh never started or that there was only one invocation.
No additional refresh is needed unless owner sources change again.

## Second fix pass terminal status

Sol CLI49601 reached terminal1 after the parent interrupted the verified CLI
(PID2090421) with SIGINT. The default-heap focused run5 had already completed
exit0 in246928ms with19 OK groups, including the preexisting open-inventory
check and all18 Task17 groups. Root:
`/tmp/holyhammer-task17-final-focused/run-5.log`.

After that success, only the selftest's unrelated-thm fixture was narrowed
(declare it just before its checked capture; rebind it to an integer after
asserting exclusion). The agent then attempted malformed `--gcthreadslaug`
and `bin/hol517 --gcthreads blur` commands (exit1/127), followed by a correctly
formed final3 rerun that was interrupted with the CLI. Final3 is not a passed
run. No owned focused test remained afterward. Other current source file
mtimes predate run5; current hashes are
`/tmp/task17-fixes2-current-source.json`.

Task17 is still incomplete: private fill_token's impossible-already-filled
guard remains despite the parent correction, final handoff/style evidence
needs completion, and independent Astra rereview plus the parent full gate
have not yet passed. No main or tracking commit for17 exists.

## Parent initialization finding (P-INIT)

A normal freshly loaded HOL heap can have Context.current_thy = NONE with
already-loaded sealed theories. The old focused run4 actually reached this
state and failed inside the generated exact Session.initialize body at
Theory.current_theory_in; moving observer startup merely avoids that call.
Production loaded_theories still unconditionally calls current_theory_in,
so initialize cannot handle this valid load-before-service lifecycle.

Fix by taking Theory.ancestry_in context "-" and adding the current theory
only when Context.current_thy context is SOME name. This is valid optional
state handling, not a purely defensive check. Add a meaningful no-current-
theory initialization regression with loaded sealed inventory, then preserve
normal Some-current captures. No new kernel API is needed. Prefer a tiny
isolated selftest probe on the ordinary fresh heap or an appropriate existing
logical-context fixture; do not build a new lifecycle framework.

## Parent disposition after third review

Astra CLI76570 completed exit0, source rejected. Parent checked R16/R17/R18
and the remaining R7 mixed-result assertion against the exact source; all
are valid. R16 is the already-recorded private memo branch. R17 constructs
only Saved/Provisional origins then raises for impossible NamespaceOrigin;
construct the origin/identity pair together. R18 currently injects only an
ordinary notification; change its one-shot action to force the fallback under
the notification gate and absorb diagnostics before completion, with missed
increase and ordinary-notification count unchanged. R7 must compare the mixed
anonymous result to expected_premise_id, not only its length. Also fix P-INIT
above. The review accepted all other prior source fixes and default-heap weak
ownership evidence. No new architecture or owner/kernel change is needed.

## Parent P-INIT fixture integration correction

The first attempted test fixture used internal Context.map_current_thy, which
is hidden by FinalContext and correctly failed compilation. Its replacement
now asserts NONE in the preexisting test_hhTheoryInventory_open_runtime and
returns that test's old context. This is NOT valid for the complete harness:
selftest.sml:4890 unconditionally opens hhStatureTest, and the earlier target
cache test later opens hhLearnUnrelatedAmbientTest (around10689). Subsequent
base tests restore contexts captured after those opens. The focused harness
skips that preceding flow, so its NONE assumption masks the integration bug.

Use the existing TEST-ONLY hhLearnSessionProbe module to retain the actual
startup Context.snapshot at module load, before any selftest body runs. This
is a reference-only fixture capture, not service initialization, namespace
extraction, I/O, or a new kernel API. Both normal and focused harnesses load
that module before their tests. Use that retained startup context for P-INIT
and restore the caller's context after its check. Revert the preexisting
inventory test/call to its original assertions/return/flow. Do not add a
None requirement to unrelated old tests, and do not change production owners.
This avoids any new helper/process/framework and avoids duplicating a special
focused prelude. Ensure the ordinary startup fixture actually has no current
theory as part of the dedicated initialization assertion.

Also make the namespace collision fixture explicit by including a foreground
`val TRUTH = boolTheory.TRUTH` declaration alongside its other test values.
The focused prelude opens boolLib; the ordinary selftest starts with testutils.
A self-contained collision avoids relying on incidental namespace exports.
These are small harness corrections; do not broaden the production change.

## Final narrow Sol correction pass — 2026-09-08

All five parent-authorized corrections, including the fixture integration
correction above, are implemented:

- R16: `fill_token` directly assigns its owning fresh token's source memo;
  the impossible already-filled branch is gone.
- R17: `raw_database` constructs each saved/provisional origin and identity
  together in the sealed/open decision. The impossible namespace rematch is
  gone, and provisional identity bytes use the same structural statement.
- R7: the mixed unresolved anonymous transition requires its singleton saved
  ID to equal `expected_premise_id` via `fact_id_equal`.
- R18: the injected scan action holds the notification gate while issuing
  `Theory.new_constant`, releases it, and calls `diagnostics` before scan
  completion. The test requires an increased missed count, an unchanged
  ordinary-notification count, dirty/pending/current-source rejection, and
  clean-scan recovery. The production event/missed/failure fence is unchanged.
- P-INIT: `loaded_theories` uses dash ancestry plus the optional current name.
  The test-only probe retains the actual startup context before any selftest
  body runs. The dedicated test restores it, checks both no-current state and
  already-loaded sealed `list` inventory with a saved binding, then restores
  the caller's empty-open context. The older inventory test is unchanged, the
  `TRUTH` namespace collision is explicit, and production has no restore.

R1–R15 retain the third-review dispositions except for the requested R7
assertion. No namespace, receipt, ownership, worker, owner-Theory, or kernel
architecture changed.

Validation on the final source:

- `timeout 300 ../../bin/Holmake selftest.exe` from `src/holyhammer`: exit0
  after every relevant edit (compile-only loader refresh).
- The initial exact focused attempt exposed the hidden final
  `Context.map_current_thy` interface and exited1. The replacement passed but
  was superseded by the parent's complete-harness fixture correction.
- Final `python3 /tmp/holyhammer-phase4-task17-focused-run.py`: exit0 in
  244426ms with `source_unchanged: true`. Status:
  `/tmp/holyhammer-task17-final-focused/checked-20260908T190352576752Z.json`;
  log: `/tmp/holyhammer-task17-final-focused/checked-20260908T190352576752Z.log`.
  The authoritative section ran20 `OK` groups: the existing inventory group
  plus19 Task17 groups, including no-current initialization.
- `tools/h4pedant/h4pedant src/holyhammer src/postkernel`: exit0.
- `git diff --check`: exit0.
- All owned loader and focused-test processes are terminal.

Current seven source hashes (handoff evidence, not parent approval):

```text
5c4e3308fb7c8aa285212f89cd64e6781793ffd4ba9c38d0494e909d179bde0f  src/holyhammer/Holmakefile
50348afcd241c181d49bb1db0da84e8aee2a8da6032c84729642de599b40c316  src/holyhammer/hhLearnSession.sig
7d091216645bbd6576b14c1b81d1a566f59c60020425c6a511bce6cc8f0b1206  src/holyhammer/hhLearnSession.sml
c57eb1f6eb0a827f2aafddcc682d1a73d0306fe176dd8fd32506bfc5d85b390c  src/holyhammer/hhLearnSessionProbe.sml
646ce3334e9e39d78e57bd46240ce588b6f0e1fe610e09320cee4b028f941051  src/holyhammer/selftest.sml
a73553cb5472119ce54386338d7e5985f5c6e92551d3207b5a8d57631b198dfc  src/postkernel/Theory.sig
1bb4a7c9043975f8476f49a055a798670c61bd168e7fb87190be2b3046ac0374  src/postkernel/Theory.sml
```

No parent fresh Astra review, mandatory full gate, commit, or Task17 completion
is claimed. Those remain parent-owned on these exact source hashes.


## Final disposition — 2026-09-08

R1–R18, P-INIT and the TRUTH fixture concern are resolved and independently
approved. Disproven earlier leads remain documented in REVIEW_17.md and were
not converted into speculative checks. The parent mandatory build and full
HolyHammer harness passed on unchanged source (2,125 checks, exit 0); main
commit `ebe5e8461`. Task17 has no remaining acceptance work.
