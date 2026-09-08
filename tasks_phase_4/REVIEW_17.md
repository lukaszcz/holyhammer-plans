# Task17 independent source review

**NOT APPROVED.** Reviewed TASK_17, its referenced plan sections and predecessor
contracts, both applicable AGENTS files, HANDOFF_17, the diff from `e2db3d77f`,
and the untracked signature/implementation explicitly. Final hashes match the
handoff. Findings concern Task17 capture/transition contracts; they do not ask
for queue18, controls19, or public wiring23.

Below, `S` means `src/holyhammer/hhLearnSession.sml`; `T` means
`src/holyhammer/selftest.sml`. Independent evidence root `E` is
`/tmp/task17-independent-review.o0nd6_pk`.

1. **P1 — Current-source certification accepts stale context and namespace.**
   `S:369–408` writes tokens only during rescan and certifies currentness using
   the token plus process-global dirty state. Ordinary namespace rebinding
   emits no TheoryDelta, so the old theorem remains “current.” Also: capture A,
   save a binding, snapshot B before rescan, rescan, then silently restore B.
   B still carries A's token, and the now-clean service returns A's inventory
   although B contains the new binding. Both fail in `E/run.log:1–5` using real
   public operations. Make context/namespace changes distinguishable at the
   foreground capture/currentness boundary; notifications and token equality
   alone cannot certify freshness. Add both regressions.

2. **P1 — Replacement symbols are treated as exact old symbols.**
   `S:548–551,583–630` compares structural names/statements and raw Dep IDs,
   without validating the old theorem's symbol identities in the sealed
   context. Delete/recreate a local constant, replace its reflexivity theorem
   under the same binding name, then successfully export via `new_theory`:
   the old theorem is retired, but promotion returns a relationship to the new
   theorem. Separately, `S:513–520` derives anonymous goal scope from owner names
   without checking goal freshness, making that retired-symbol goal durable.
   `E/replacement/run.log:3–8` demonstrates both failures and the actual unequal
   constant identities. Validate type/constant identity and freshness before
   exact promotion or anonymous durability; changed evidence must be recomputed
   or retained provisionally. Cover type replacement as well.

3. **P1 — Anonymous captures cannot retain/recompute their original proof.**
   `S:51–53,497–522` discards the goal, source, and actual provisional premise
   bindings. It retains only saved IDs and unresolved strings; with a local
   goal and no premises it can reduce to `{scope=NONE,premises=[],unresolved=[]}`.
   Different original goals become indistinguishable, and the opaque API
   provides no recovery/transition operation. Preserve the captured goal,
   context/source association, and every supplied premise binding so subsequent
   exact promotion/recomputation is practical. Test recovery of the full input,
   not merely the number of unresolved strings (`T:12363–12372`).

4. **P2 — Successful direct export has no usable sealing transition.**
   `S:185–189,574–577` recognizes sealing solely through runtime inventory's
   graph hash (`hhTheoryInventory.sml:580–589`). Actual ordering is
   `Theory.sml:1081` notification, `1204–1205` file commit/kernel sealing,
   and graph insertion only at `1278–1280` in `new_theory`; `hash_in:360–361`
   reads that graph. Direct `export_theory` therefore succeeds and seals the
   kernel, yet rescan/promotion still says “no confirmed sealed revision”
   (`E/run.log:6–10`). Provide a verified completed-export transition without
   requiring the user to open another theory. Do not infer success from the
   pre-serialization notification. Existing tests exercise only `new_theory`.

5. **P2 — Every rescan permanently retains an entire source.**
   `S:66,336–358` allocates a fresh token each scan, then filters history only
   for that fresh token, so nothing is reclaimed. The private service list
   roots every context, inventory, theorem binding, and encoded statement;
   callers cannot release history. The exact implementation probe retains
   102 synthetic source records after 102 begin/finish scan transitions
   (`E/fence/run.log:4–5`). Give history
   ownership/reclamation semantics that preserve externally live snapshots
   without retaining all scans for the process lifetime.

6. **P2 — Alias discovery makes each full rescan quadratic.**
   `S:261–269,292,305` scans the complete DB for every DB binding, despite
   building a dependency index at `244–259,303`. For N numbered bindings this
   performs N-squared candidate examinations/Dep reads before namespace work.
   This runs on foreground initialization and every rescan. Build alias groups
   in the existing index and reuse them, following the already implemented
   approach in `hhLearnBase.sml:297–330`.

7. **P2 — Acceptance tests overstate hook and transition coverage.**
   `S:435` hardcodes both hook-work counters to zero; `T:12303–12317` tests those
   constants and an unrelated unchanged marker, neither of which observes term
   walks or disk access. `T:12408–12440` injects the learning failure only when
   another hook already aborts export. Add an observable hook-work regression
   and an otherwise valid export with the learning failure. The latter actually
   passes independently (`E/run.log:6–7`) but is absent from the landed tests.
   Add the failed freshness/transition probes above and check exact promotion
   relationships; the current positive test checks only count and Saved kind.

8. **P3 — Promotion duplicates its complete signature encoding.**
   `S:583–610` repeats the same serialization for old and fresh binding sets,
   including four repeated `binding_signature` calls per binding. Factor one
   encoding/comparison helper so adding a compared field cannot update only
   one side. This is a small behavior-preserving simplification.

The missed-event lead is **fixed**: `finish_scan` compares missed/failure
counts as well as event serial, and the fallback read/clear is synchronized.
An independent exact-source probe forces a missed event during a scan,
absorbs it through diagnostics before completion, and verifies that completion
cannot clear it; a subsequent clean scan recovers (`E/fence/run.log:1–3`).
Hook bodies currently contain no term walks/disk work or training wait, and
use a short fallback gate rather than claiming `timed_access` bounds mutex
acquisition. No production `Context.restore` or worker namespace evaluation
was found. Preload capture, disjoint namespace/Saved identities, ordinary
aliases, and sealed-only anonymous scope inside scratch are implemented.

No false-empty dependency finding is established: current `Dep.depidl_of`
(`src/prekernel/Dep.sml:39–49`) is total; unresolved raw IDs remain present,
and base evidence retains original count/intact state. The catch returning
`[]` is unnecessary, but it does not demonstrate a broken proof on this kernel.
An exact-copy `with_mutex` cancellation stress run found no leaked mutex in
2,000 attempts; the existing synchronized helper also passed 2,000 controls
(`E/locks/run.log`). This is bounded evidence, not a proof about every interrupt
interleaving; no speculative lock finding is raised.

Executed evidence and restoration:

- Inspected Sol's `run-8.log` and `run-final2.log` under
  `/tmp/holyhammer-task17-focused.pWk8NiBK`: eight executed OK groups each.
  Its copied contract code matches the repository, apart from one trailing
  blank line. Loader-only Holmake success was not counted as a test run.
- All four independent `Holmake selftest.exe` commands exited 0. Actual
  redirected `bin/hol --gcthreads=1 run --holstate=.../bin/hol.state selftest`
  runs exited: public probe **1** (three failures), replacement probe **1**
  (two failures), fence **0**, locks **0**. Timeouts were respectively
  180/120/45/45 seconds; each had its own `/tmp` state and scratch paths.
  The fence module changes only the copied structure header to expose
  internals; the lock helper is copied verbatim. Logs, sources and exit files
  are retained in E. No source was piped into HOL.
- `tools/h4pedant/h4pedant src/holyhammer` and `git diff --check`: exit 0.
  Removing only the Task17 insertion reproduces the entire original harness
  byte-for-byte. `T:12484–12490` runs the new tests once in the parent and
  skips configuration-isolation children. No temporary repository guard was
  installed. All owned runs ended; no builds overlapped.
- No repository source, PROGRESS, branch/worktree, commit or merge changes
  were made.
  No broad/full harness or upto-parallel gate ran; those remain parent-owned
  after source approval and are recorded separately.

Reviewed source SHA-256 values (unchanged at completion):

```text
4acc52c8855a8eb60b12ff89c08025f47efb0081ad83651e5363991f95081690  src/holyhammer/Holmakefile
f9e190051ef5bb7c69672dc4b7f6781c8f78fe7c1c070c6b67f4629a3322efa8  src/holyhammer/hhLearnSession.sig
2bde5acd138cdcd34474ccedb4f502060f45a58e8dc5d87632abcb9a8f8c3184  src/holyhammer/hhLearnSession.sml
3527a64209ce0ea38e99adaf64bdfe33a6e40dbcb7bb707be80260f2672a0b32  src/holyhammer/selftest.sml
```


## Independent rereview of interrupted first fix pass — 2026-09-08

**NOT APPROVED; partial source rejected.** This supersedes neither the initial
findings nor the parent's final gates. Read TASK_17, REVIEW_17, FIXES_17,
HANDOFF_17, the parent decisions file, applicable root/HolyHammer AGENTS,
relevant plan contracts, and all current changed/untracked source. Initial
four-source hashes are `/tmp/task17-impl-source.json`; the current hashes below
differ. `HANDOFF_17` describes the initial implementation and its acceptance
claims are stale, **not fix evidence**.

Parent terminal evidence: Sol **CLI66094 TERMINAL1, no final message**. The
parent sent SIGINT to that CLI after the final focused test had already exited
with memory exhaustion at `--maxheap=16384`. The last compile-only runtime
refresh **PASSED**. Run3 exhausted the default heap after the observer group;
run8 printed its assertion groups at 16GiB, but establishes neither ordinary
harness memory compatibility nor reclamation. Its appended supervisor note is
**not selftest output**; that test had already exited and no signal was sent
to it. Final run's heap abort is an executed-test failure, not just a loader
problem. No unsafe namespace cast was executed by this reviewer.

Here `S` = `src/holyhammer/hhLearnSession.sml`, `T` = the directory's
`selftest.sml`, and `Y` = `src/postkernel/Theory.sml`. New independent evidence
`E2` = `/tmp/task17-partial-rereview-918ga3gz`.

### Disposition of every original issue

1. **R1 — Partially fixed; blocked by R9.** `S:415–470` atomically installs and
   returns the exact context using pure `Context.Data.put` in `gen_update`.
   Currentness checks actual Context pointer, sorted namespace names/theorem
   identities, a second context read, and dirty state. Thus a mutated
   pre-rescan restore cannot certify its old-token source. Ordinary restored
   snapshots recover their own memo when namespace and service state agree.
   Actual-value stamps distinguish real rebinds while ignoring unrelated/no-op
   declarations; no-op behavior still lacks a regression. Two captures own
   distinct tokens/memos; a late fill cannot overwrite the other capture's
   context slot. Restore between installation and extraction does not redirect
   captured DB reads. An unfinished token produces NONE, not a false source.
   These source-level improvements do not excuse the unsafe extraction in R9.

2. **R2 — Source fix present.** `S:563–579` checks every goal assumption and
   conclusion with `uptodate_term_in`, and both compared theorems with
   `uptodate_thm_in` in the destination context. Constant/type retirement can
   no longer pass solely through equal printed names, statement text, or Dep
   numbers. Replacement produces recomputation/provisional goals. Tests now
   include replacement types and constants; their executions on the unsafe
   version are not acceptance of the final fix.

3. **R3 — Source fix present; coverage incomplete under R7.** The opaque
   anonymous record/getters retain original source/context, complete goal,
   ordered actual premise bindings, and original unresolved names.
   `transition_anonymous` rederives against the destination with the shared
   evidence/freshness comparison; it preserves original inputs across later
   transitions. Missing/namespace premises remain explicit and provisional.
   No same-named replacement rewrites the original goal or discards a premise.

4. **R4 — Incomplete; R10 and R11 are blockers.** Receipt installation is
   Theory-owned and occurs after actual `.dat` serialization/hash, all final
   file commits, and sealing (`Y:1236–1280`), never at ExportTheory notification.
   No early Graph insertion, serialization format/inference changes, or new
   kernel primitive were introduced. Segment/signature pointer validation
   handles ordinary later mutation and restoring an exact old snapshot, but
   publication is not bound to the segment actually serialized. Parent/ancestry
   semantics are also inconsistent. Live hash fallback was added correctly.
   A bounded weak-reference probe with a live-slot positive control passed:
   the current validity closure did **not** retain an unrelated earlier Context
   slot after its removal (`E2/ownership/run-2.log`). No closure-history leak is
   established; immutable receipt root fields remain a simple way to make the
   corrected evidence explicit, not a separate mandatory framework.

5. **R5 — Ownership architecture corrected; reclamation evidence missing.**
   `S:43–51,373–424` uses a fresh token with one-fill source memo. Captured
   logical data is immutable after filling; Context snapshots and explicit
   handles retain it. Service state/active_service has no source history list.
   Each fill has one owning capture, and separate scans cannot refill another
   token. The missed-during-scan fence still compares event serial, absorbed
   missed count and failure count, with synchronized fallback read/clear; the
   previously passing fence was not rerun unchanged. The restored-snapshot
   checks in `T:12412–12433` prove retention, **not unheld-token/source
   reclamation**. No weak/GC/release regression exists in the patch. Resolve
   R14 before calling ownership/memory acceptance complete; the receipt-only
   weak test above does not test the learning source cycle.

6. **R6 — Source fix present.** `S:273–305` builds indexed alias groups, reuses
   them in `finish_binding`, and preserves the first DB binding as dependency
   authority. Aliases follow DB encounter order, consistently with the existing
   `hhLearnBase` pattern. The former per-binding complete-DB alias scan is gone.
   The new alias test compares ordered names; first-authority resolution still
   deserves an exact assertion under R7, not a different indexing framework.

7. **R7 — Still open.** Observer counters now measure invoked extraction/store
   boundaries, have positive controls, and verify that the registered callback
   ran without those calls (`T:12201–12225`). Hook call-graph inspection finds
   no term walk, disk I/O or training wait. A learning-hook failure now occurs
   during an otherwise valid export. But R12/R13/R14 prevent accepting the
   harness. Also `T:12520–12536` accepts swapped saved-fact destinations: it
   checks count, Saved kind, and presence of old identities, never each exact
   `(old identity, expected saved fact_id)` pair. Assert exact mapping equality
   with destination facts, and exact anonymous destination premise IDs rather
   than length alone (`12543–12545`). Complete the requested two distinct
   **local** goals/full hypotheses recovery and successful fully resolvable
   anonymous transition; the present distinction uses sealed TRUTH/FALSITY.
   Add safe unrelated-thm exclusion/no-op namespace checks, first-binding
   dependency authority, and the receipt race/load cases in R9–R11. Preserve
   the established missed-during-scan case when updating the exact-source
   harness. These are the requested contracts, not success-only stress runs.

8. **R8 — Fixed in source.** `binding_evidence_equal` is shared by promotion and
   anonymous transitions, comparing owner/name, complete stored statement,
   DB class, ordered raw dependencies and actual theorem freshness. Duplicate
   old/fresh encodings are gone. Promotion source matches each old local name
   to the same qualified artifact fact name; no swapped-mapping source bug was
   found (the missing exact test remains R7).

The separately requested dependency-catch cleanup is **done**: `S:180`
returns `Dep.depidl_of` directly. The remaining `depnumber` catch handles the
actually partial `Dep.depid_of` on unsaved theorems; it is not the unnecessary
catch and should stay. No speculative dependency or cancellation finding is
added.

### New actionable findings in the partial fix

9. **R9 / P1 — Unchecked namespace values are cast to kernel theorems.**
   `S:247–258`, specifically line 255, and its probe copy use
   `RunCall.unsafeCast` after `smlExecute.is_thm_value`. The classifier at
   `smlExecute.sml:70–77` accepts any printed basename `thm`, including a
   top-level value of unrelated `Other.thm`; `CodeTree.evalue` does not validate
   its kernel representation. Capturing it then calls theorem accessors on a
   non-theorem. This is conclusive source rejection; no malformed cast was
   run. Use compiler-type-checked foreground extraction (the existing
   `mlThmData`/`smlExecute` path supplies it), retaining actual theorem values,
   and safely exclude unrelated-thm values in a regression. Foreground typed
   lookup execution is explicitly allowed; workers still receive values only.

10. **R10 / P1 — Receipt can certify a different segment from the committed
    bytes.** `Y:1155` obtains facts/thydata/mldeps from `scrubCT()` segment A;
    line 1156 separately snapshots B. A write/restore between these operations
    makes B's segment differ, yet `make_completed_export` derives its validity
    roots from B (`305–315`) and publication checks only those roots. With B
    still current at line 1280, it installs the hash of A's serialized facts
    as B's completed revision. The former `"scrubbed segment changed"`
    exception is gone, but removing it did not bind the evidence correctly.
    Preserve the actual serialized segment/signature/parent roots and publish
    only when those roots still match. Withhold an invalid receipt while
    allowing the existing successful export to complete; do not add a new
    defensive export failure. Parent names at 1162 and serialized parent IDs
    at 1212 are also separate live reads and must identify the same evidence.

11. **R11 / P1 — Receipt parent roots disagree with ancestry and live readers
    after a graph-only load.** Receipt validity ignores Graph changes.
    `parents_in` returns stored receipt parents (`Y:422–430`) while
    `ancestry_in` uses the current fringe (`431–434`); live `parents "-"`
    bypasses the receipt (`440`). E2 directly exports a tiny theory, then uses
    the existing `Theory.link_parents` loader operation for an empty sibling.
    The hash receipt remains readable, ancestry acquires the sibling, and
    `Theory.parents "-" <> Theory.parents_in context "-"`: **two executed
    failed assertions** in `E2/run.log`. This also makes `hhLearnData`'s closure
    construction inconsistent: ancestry enumerates nodes unreachable through
    receipt parents. Make named revision ancestry/parents agree with exact
    completed parent identities and preserve live/captured parity. Keep
    loaded-fringe inventory complete independently (a narrow Theory-owned
    loaded-name read is allowed if required); do not solve it with early graph
    insertion or by dropping newly loaded roots. Cover subsequent ordinary
    load/new_theory/re-export and exact old-snapshot reads.

12. **R12 / P2 — The observer tests maintain a second production body.**
    `src/holyhammer/hhLearnSessionProbe.sml` contains the full implementation
    plus observer prelude, built by `Holmakefile:40–43,76`. It currently matches
    the production body after the advertised five call-site and identity
    substitutions (independently normalized comparison passed), but nothing in
    the build/test flow enforces or regenerates that match. A future production
    hook change can silently leave the observer green on obsolete code.
    Generate the exact instrumented copy from the current source in `/tmp`
    during the harness workflow; do not maintain a duplicate implementation.

13. **R13 / P2 — Namespace lifecycle setup runs in configuration children.**
    `T:12188–12199` calls `initialize` and current-source capture at top level,
    outside `HHCONFIG_TEST_ROOT`; only the final three test calls are guarded.
    Every isolation child therefore performs extra full captures and changes
    learning lifecycle state. Put the entire setup/rebind/check lifecycle
    under the parent-only guard while preserving real foreground declarations.

14. **R14 / P2 — Memory acceptance remains failed and reclamation untested.**
    The normal `selftest.exe` recipe has no enlarged maxheap. The fix's default
    run exhausted memory, run8 required 16GiB, and the final run exhausted even
    16GiB. Source/token reclamation was never tested: removing the service list
    and recovering held snapshots are insufficient. Use scoped captures or
    bounded isolated cases so unnecessary snapshots/descriptors are released;
    add an observable unheld-memo/source reclamation check with held-snapshot
    and explicit-handle positive controls. Establish a bounded result compatible
    with the normal harness after fixing R9, rather than increasing heap
    limits. These failures do not by themselves prove a particular production
    history leak; that diagnosis remains open. The full gate remains the
    parent's job after source approval.

15. **R15 / P3 — Temporary focused test remains in the source tree.**
    `src/holyhammer/task17FocusedSelftest.sml` is still untracked, contains a
    second copied test section, and is named in the final heap-abort log.
    Remove it from the intended final production diff; keep temporary focused
    harnesses in `/tmp` and the authoritative test flow in `selftest.sml`.

### Verification and terminal evidence

- Last runtime refresh `/tmp/task17-fix-upto-holyhammer-final.log` records
  postkernel upload, rebuilt `hol.state0`, rebuilt dependent `bin/hol.state`,
  AI exports and HolyHammer, ending `Hol built successfully.` File times agree:
  Theory source 17:33:55, Theory.uo 17:34:06, hol.state0 17:34:27, hol.state
  17:37:38, HH module/loader 17:37:39–40 UTC. E2's direct-export hash assertion
  actually executes the new Theory owner behavior from that runtime. No new
  primitive was added, so no second-kernel primitive implementation is due.
- E2 receipt probe: `timeout 60 <repo>/bin/Holmake selftest.exe`, exit **0**;
  redirected `timeout 30 env HOLDIR=... HOL4_HAMMER_DIR=... HOL4_SCRATCH=...
  <repo>/bin/hol --gcthreads=1 run --holstate=<repo>/bin/hol.state selftest`,
  exit **1**, two semantic failures and three positive controls. Only Theory
  and normal core/testutils code loaded; no learning namespace scanner ran.
- E2 ownership probe: initial temporary prelude had the wrong `Weak.weak`
  argument type (loader creation exit 0, execution static error exit 1, no
  assertions). Corrected only that `/tmp` prelude; Holmake exit **0**, actual
  run exit **0**, both weak-reference assertions OK (`ownership/run-2.log`).
  Same 60/30-second limits, no raised heap limit. This is bounded evidence
  against the specific receipt-closure retention lead, not token reclamation.
- Removing only the new Task17 insertion restores HEAD's original
  `selftest.sml` byte-for-byte; no old test calls/guards were removed.
  `git diff --check` exited **0**. Complete source hashes remained unchanged
  during review. No unchanged passing fence/cancellation checks were rerun.
- All owned commands reached terminal status; no overlapping builds/runs,
  source edits, subagents, branches/worktrees, commits, merges or PROGRESS
  edits. Only this review and isolated `/tmp` evidence were written. No broad
  or full test run and no mandatory `upto-parallel`/fullHH acceptance gate was
  run by this reviewer. **Source remains rejected.**

Current reviewed SHA-256 values (partial patch, not an approval):

```text
4f1bfbcaa610eb519cd597c3b43281bfb2f95a3c083a7455090ffde49852ac11  src/holyhammer/Holmakefile
8461712e7bfdf530fc0559c55f0dc572e0a47d0736bdb89a1a1a03022cba216c  src/holyhammer/hhLearnSession.sig
b712575946b1c3a521d731558b9114c91b2bd75622256e7ae11e66f4e3a63416  src/holyhammer/hhLearnSession.sml
f591f1d2e9778b269fa0e75d44fd7e37dce4f34c028bf4b9d35a8e6d7fe31da8  src/holyhammer/hhLearnSessionProbe.sml
930f60b17d1105496671bbad0211ff845e18ad29c55178bc43e897b58f8852d1  src/holyhammer/selftest.sml
af9744cae6a8a5d74becfbef8c5efa4c48873f6365c90b6962f774e436a7f19a  src/holyhammer/task17FocusedSelftest.sml
a73553cb5472119ce54386338d7e5985f5c6e92551d3207b5a8d57631b198dfc  src/postkernel/Theory.sig
bcae49bd85c44f2bce1d83a844e4f6451b0c2b6c2d1bd67294fedb747ef02597  src/postkernel/Theory.sml
```


## Independent review of second Sol fix pass — 2026-09-08

**NOT APPROVED.** Source review completed across all seven final changed/
untracked source files. Read the root and HolyHammer AGENTS, TASK_17,
TASK_01/08/15 contracts, phase-4 §§1–4, 8.1, 8.3, 9.4, 10.1, HANDOFF_17,
FIXES_17, this review, and the parent's architecture decisions in
`/tmp/holyhammer-phase4-task17-next-fix-design.md`. No source edits or new
execution probes were needed to establish the remaining blockers. Here
`S` = `src/holyhammer/hhLearnSession.sml`, `T` = `src/holyhammer/selftest.sml`,
`Y` = `src/postkernel/Theory.sml`, `P` = `hhLearnSessionProbe.sml`.

### Dispositions of R1–R15 and parent corrections

1. **R1 — Fixed in source; focused evidence present.** `S:413–480` installs
   and returns the exact token-owning Context atomically, then certifies its
   pointer, actual namespace names/theorem pointers, a second Context read,
   and dirty state. `T:12200–12254,12349–12355,12469–12490` checks real
   rebind, no-op binding, intermediate pre-rescan restore, and exact retained
   snapshot recovery. These namespace operations, including `current_source`
   and `source_is_current`, are foreground-only; captured worker-facing
   readers/load/assembly do not evaluate lookup strings or restore Context.
2. **R2 — Fixed.** `S:570–585` validates all hypotheses/conclusion and both
   compared theorems in the destination. `T:12733–12793` verifies distinct
   replacement constant/type identities, retired theorem detection,
   recomputation and provisional retired-symbol anonymous goals. Run5 passes.
3. **R3 — Fixed.** Original source, full goal, ordered actual premise bindings
   and unresolved input remain recoverable through the opaque API and later
   transitions (`S:588–653`). Tests recover two different local goals with
   full ordered hypotheses and complete mixed input; a fully resolvable
   transition becomes durable. Exact mixed-result coverage remains under R7.
4. **R4 — Fixed with R10/R11.** Receipt creation follows actual serialization,
   hash, file commits and sealing (`Y:1185–1313`). Direct export now supports
   promotion without opening another theory. Export notification alone and
   failed export still cannot seal captured evidence. Run5 exercises both.
5. **R5 — Ownership fixed and tested.** Tokens own one-fill source memos;
   source/token/Context cycles have no service history root. The marker is a
   source-owned `unit ref`, not a service-rooted substitute. `T:12863–12904`
   uses actual Weak.weak/fullGC with held-snapshot recovery, an explicit
   source-handle positive control, and an unheld-source release assertion.
   Run5 passes all controls at the ordinary heap. Remove R16's private guard.
6. **R6 and parent alias-list correction — Fixed.** `S:266–303` preserves
   first DB authority, accumulates aliases by cons, reverses once per key,
   and shares the finalized list across group members. No per-binding full
   DB alias scan or append-built quadratic group remains. Tests compare
   ordered aliases and the dependent's exact first-authority provisional ID.
7. **R7 — Mostly fixed, still open in two specific places.** Promotion tests
   now compare each old identity to its expected destination fact_id;
   full local goals/inputs, fully resolvable transitions, real namespace
   behavior, alias authority, valid export despite hook error, and receipt
   graph/mutation races are exercised. Generated observer controls are real.
   However, the mixed unresolved anonymous transition at `T:12624–12637`
   still checks only `length (anonymous_premises transitioned) = 1`.
   Compare that result to `expected_premise_id` with `fact_id_equal`, as the
   fully resolvable case already does; the explicit prior request included
   this mixed case. The missed-during-scan coverage also remains incomplete
   as detailed in R18. These are test gaps, not newly proven transition or
   fence implementation failures.
8. **R8 — Fixed.** Promotion and anonymous transition share
   `binding_evidence_equal`; repeated signature encodings are gone.
9. **R9 — Fixed.** `S:249–264` reuses compiler-typed
   `mlThmData.unsafe_namespace_thms`, whose bulk getter falls back to typed
   individual extraction. No unchecked Thm cast or retained namespace
   descriptor remains. The unrelated `Other.thm` value is excluded by type
   checking. Run5's expected compiler rejection diagnostics are not failed
   selftest assertions. The final fixture lifetime delta is reviewed below.
10. **R10 — Fixed in source.** `Y:1188` retains the actual scrubCT result;
    `Y:391–403` captures segment/name, parent IDs, signature/graph roots and
    type/constant lists in one read-only Context.gen_update. Existing
    Type/Term enumerators and Context.snapshot are reads; no nested mutation,
    data writer, hook, formatting or I/O runs under this mutex. Sig/doc/struct
    outputs reuse captured parents and applicable type/constant metadata.
    Publication checks actual scrubbed segment against captured segment, then
    current name/segment/signature/graph roots (`Y:333–350`); mismatch withholds
    the new receipt without introducing an export exception. The data-writer
    mutation regression exercises post-capture mismatch and successful export.
    The earlier scrub-to-metadata gap is closed by the explicit source check;
    no claim is made that the writer test executes that earlier gap.
11. **R11 — Fixed.** Graph pointer changes invalidate live receipt reads;
    retained snapshots keep old roots. Hash, parents and ancestry use coherent
    graph/receipt identities, and live wrappers use the same snapshot readers
    (`Y:316–321,430–476`). Graph-only sibling load invalidates the receipt and
    returns the open current theory to full-fringe ancestry; session capture
    therefore includes those loaded roots. Re-export and ordinary new_theory
    preserve graph transitions, without early Graph insertion. Run5 covers
    sibling load, re-export, mutation, old receipt restore and new_theory.
    Bootstrap `parents/ancestry "-"` still uses the fringe when current_thy is
    NONE, by source inspection. The disproven E2 receipt-closure leak remains
    disproven; no replacement ownership requirement is introduced.
12. **R12 — Fixed.** P is a compact conventional test module. Its lazy
    `hook_contract` reads the actual production source, applies checked
    substitutions, compiles/executes the generated body under a temporary
    path, and removes it. There is no maintained second production body.
    Extraction/storage positive controls and a notification-count control
    establish observed calls and actual callback execution; hook call-graph
    inspection confirms no term walk/storage/training operation in the hook.
13. **R13 — Fixed.** All new namespace declarations, service initialization,
    generator execution and lifecycle test calls are inside functions invoked
    only under `HHCONFIG_TEST_ROOT = NONE` (`T:12907–12917`). Loading the probe
    module itself does not initialize or scan a service.
14. **R14 — Focused memory criterion met.** Run5 executes the actual focused
    section at default heap, including weak ownership controls, with 19 OK
    groups. The earlier enlarged-heap failures are not substituted for this
    result. Whole-harness memory/integration acceptance remains parent-owned.
15. **R15 — Fixed.** `task17FocusedSelftest.sml` is absent. Removing only the
    Task17 insertion reproduces HEAD's original selftest.sml byte-for-byte.

The unnecessary `dependencies` fallback remains removed; `depnumber` still
handles the genuinely partial unsaved-theorem case. No new dependency-empty,
lock cancellation or receipt-closure leak finding is established.

### Remaining numbered findings

16. **R16 / P3 — Requested private fill correction was not applied.**
    `S:375–378` still reads the memo and raises on an already-filled token.
    Its sole call is `S:425`; the owning rescan obtains a freshly allocated
    private token from `begin_scan` and fills it once. This is precisely the
    impossible-state defensive branch prohibited by the user and explicitly
    rejected by the parent. Assign `memo := SOME source` directly, retaining
    the existing ownership architecture and tests.
17. **R17 / P3 — A second unreachable defensive exception remains.**
    `S:215–230` constructs `origin` locally as SavedOrigin or
    ProvisionalOrigin, immediately rematches it, and raises for
    NamespaceOrigin, which cannot be constructed on this path. This also
    violates the no-purely-defensive-check instruction. Construct the origin
    and corresponding identity together in the existing sealed/open decision
    (or an equally small restructuring), removing the impossible alternative.
    No new validation framework or test for this impossible case is needed.
18. **R18 / P2 — The landed fence test does not force an absorbed missed event
    during a scan.** `T:12430–12440` injects a normal Theory.new_constant while
    the notification gate is free: cheap_notify acquires it and increments
    event_serial. The separate contended case at `12442–12462` occurs before
    the next rescan begins. Thus both tests would pass if finish_scan stopped
    comparing missed/failure counts and checked event_serial alone. Preserve
    the previously established scenario in the authoritative harness: use the
    one-shot scan action to hold the notification gate, deliver a notification
    through the fallback path, release the gate, absorb it through diagnostics
    before scan completion, and assert dirty/pending/current rejection followed
    by clean-scan recovery. Assert the missed count increases while the normal
    notification count does not, so this cannot silently become an ordinary
    event test. Existing source comparisons at `S:401–402` are correct; this
    finding concerns the explicitly required regression.

### Evidence, final fixture delta and limitations

- Parent terminal record: Sol CLI49601 was interrupted, TERMINAL1, no final
  message; no owned test/build remained. The first actual compile-only refresh
  `/tmp/task17-final-compile-only.log` passed0 in215208ms. The subsequent cached
  `/tmp/task17-compile-upto-parallel.log` passed0 in4887ms. Both existing logs
  were inspected and end `Hol built successfully.` The first did run.
- `/tmp/holyhammer-task17-final-focused/run-5.log` contains 19 executed OK
  groups (one preexisting inventory plus18 Task17), including ownership as
  the final group. Parent terminal evidence records exit0 in246928ms under
  timeout300. Its inspected selftest.exe invokes actual
  `bin/hol --gcthreads=1 run --holstate=<repo>/bin/hol.state selftest`, with no
  enlarged maxheap. The isolated selftest.sml mechanically reads/executes the
  authoritative repository section through PolyML.use; loader success alone
  is not counted as execution.
- After run5, the parent reports only the unrelated-thm fixture lifetime was
  narrowed. Current `T:12210–12238` declares it immediately before the checked
  capture, proves absence from that captured namespace, then rebinds it to an
  integer. This retains the rejection test and removes later repeated typed
  failures; neither form contributes a theorem to the namespace stamp. The
  preceding real rebind and subsequent no-op/restore checks remain meaningful.
  Reviewed as a small source delta against run5, not claimed to have executed
  successfully itself. The malformed repeats exited1/127; final3 was
  interrupted and is NOT passed evidence (its log has only two OK groups).
- All seven hashes below match `/tmp/task17-fixes2-current-source.json`.
  `git diff --check` and `tools/h4pedant/h4pedant src/holyhammer src/postkernel`
  exited0. Original harness byte comparison passed; temporary focused source
  absence was checked. No costly success-only repeat, build or new HOL probe
  ran during this review because source/coverage blockers already establish
  rejection. No later parent validation is claimed.
- Only REVIEW_17 was appended. No source/PROGRESS edits, subagents, branches,
  worktrees, commits or merges. All reviewer-owned commands are terminal;
  no test/build processes were started. Mandatory upto-parallel with `-t`
  and full HolyHammer remain the parent's gate after source approval.

Reviewed SHA-256 values (not approval):

```text
5c4e3308fb7c8aa285212f89cd64e6781793ffd4ba9c38d0494e909d179bde0f  src/holyhammer/Holmakefile
50348afcd241c181d49bb1db0da84e8aee2a8da6032c84729642de599b40c316  src/holyhammer/hhLearnSession.sig
f323bd80198d329d64e34a245b2484c28221f743f4cf64d9e0ae4ceb7cfe69f1  src/holyhammer/hhLearnSession.sml
9de5e666a5a141150df0bffef4efe4ec4e5278cf48acf99ad5ea65d237337ac7  src/holyhammer/hhLearnSessionProbe.sml
81a58677973be21d1c927a2a74a5410ff5d1cbdddc5047fe204a34cbc6c42be4  src/holyhammer/selftest.sml
a73553cb5472119ce54386338d7e5985f5c6e92551d3207b5a8d57631b198dfc  src/postkernel/Theory.sig
1bb4a7c9043975f8476f49a055a798670c61bd168e7fb87190be2b3046ac0374  src/postkernel/Theory.sml
```


## Independent final narrow review — 2026-09-08

**SOURCE APPROVED.** All remaining source findings are closed; no new
numbered finding. This is source approval with final focused execution,
not Task17 completion or the later parent-owned full gate.

Read the root/HolyHammer AGENTS, TASK_17 acceptance, latest REVIEW_17,
HANDOFF_17 and FIXES_17 (including both late fixture corrections), Sol3's
terminal handoff/log, the prepared runner and its actual JSON/log paths.
Compared the exact prior candidate from
`/tmp/task17-fixes2-current-source.json`: reversed the recorded Sol3 hunks
and final fixture additions in memory, verified reconstructed prior bytes
against every prior SHA-256, then reviewed the resulting narrow diff.
Evidence: `/tmp/task17-astra4-review-2f387l_y/narrow.diff` and
`reviewed-source.json` in that directory. Only Session, Probe and selftest
changed; Holmakefile, Session signature and both Theory owner files match
the prior accepted candidate exactly.

### Remaining issue dispositions

- **R16 — Closed.** Session:381 directly assigns the memo. The sole caller
  remains the owning rescan: begin_scan allocates a fresh private token,
  rescan installs its Context and fills it once. No new ownership root or
  branch; snapshot/handle retention and unheld reclamation remain intact.
- **R17 — Closed.** Session:215–240 constructs origin and identity together.
  Saved IDs still use the identical saved_fact_id_in input and canonical
  prefix. Provisional bytes retain the identical field order and framing
  of service, generation, owner, name and structural statement. Computing
  that same statement once also supplies the row's statement field. The
  impossible NamespaceOrigin exception is gone; no replacement check.
- **R7 mixed anonymous ID — Closed.** selftest:12652–12676 compares the
  singleton saved result to the sealed destination's expected_premise_id
  using fact_id_equal, while retaining provisional status, original missing
  input, ordered original bindings and unresolved namespace identity.
- **R18 / R7 missed-during-scan coverage — Closed.** selftest:12450–12474
  injects an action after begin_scan. It holds the actual notification gate
  during new_constant, forcing cheap_notify's trylock fallback, then releases
  the gate and calls diagnostics inside that action. The recorded absorbed
  state already has increased missed count and unchanged ordinary notification
  count before capture/finish_scan. Post-completion assertions repeat those
  counter checks and require dirty state, one pending request and rejected
  current_source; a clean rescan restores currentness. Thus the regression
  would reject an event-serial-only completion fence even after diagnostics
  cleared the fallback latch. The existing separate thread-contention case
  and production event/missed/failure fence remain unchanged.
- **P-INIT — Closed.** Session:187–189 uses dash ancestry and the optional
  current name; sorting/deduplication preserves Some-current inventory.
  Existing Theory.parent_ids_in handles NONE with the loaded graph fringe.
  Probe:7 retains only the actual startup Context reference. The normal
  selftest.uo dependency list loads Probe before selftest.sml, as does the
  focused harness. selftest:12195–12213 restores that snapshot, initializes
  the real service, requires both startup/captured current_thy NONE and a
  sealed loaded list inventory entry plus an actual saved list binding,
  then restores the caller's context. The original inventory test/call is
  reverted exactly; the invalid later-NONE assumption and hidden
  Context.map_current_thy use are absent. No new kernel API or owner refresh.
- **TRUTH integration lead — Resolved by explicit fixture.** The normal
  body opens testutils while the focused prelude additionally opens boolLib.
  selftest:12216 now declares `val TRUTH = boolTheory.TRUTH` through the
  foreground namespace executor before capture. The collision assertion
  therefore has its own binding and does not depend on incidental prelude
  exports. No production namespace checks or further probe are needed.

All other R1–R15 dispositions from the preceding review stand. The small
changes preserve exact-context/namespace freshness, first-binding authority,
source ownership, complete anonymous inputs and receipt/promotion contracts.
Theory source and interfaces are unchanged. No new worker namespace access,
production Context.restore, service initialization at probe load, defensive
branch or additional architecture was introduced. New service/namespace work
still runs only in the parent-only Task17 calls. Removing just the Task17
insertion reproduces HEAD's original selftest.sml byte-for-byte, including
the original inventory function and unconditional call.

### Actual terminal evidence and limits

- Sol3's completed final handoff is `/tmp/task17-sol-fixes3-final.md`.
  Its log records the final `timeout 300 ../../bin/Holmake selftest.exe`
  from src/holyhammer succeeding in179ms (line10347), then the exact prepared
  focused runner. Loader creation is not counted as execution.
- Final status:
  `/tmp/holyhammer-task17-final-focused/checked-20260908T190352576752Z.json`.
  Actual command: `<repo>/bin/hol --gcthreads=1 run
  --holstate=<repo>/bin/hol.state selftest`, cwd
  `/tmp/holyhammer-task17-final-focused`; ordinary heap, no maxheap override,
  runner timeout360. Started19:03:52.577751Z, finished19:07:57.003945Z,
  exit **0**, elapsed244426ms, `source_unchanged: true`.
- The matching `.log` contains **20 executed OK groups**, including the
  original inventory group and19 Task17 groups. The inspected harness reads
  the authoritative repository section and executes it with PolyML.use.
  The expected unrelated-Other.thm type-rejection diagnostics are followed
  by passing assertions. Every before/after hash equals the reviewed bytes.
- The earlier checked-185428 attempt exited1 on hidden map_current_thy.
  Checked-185646 exited0 but used the superseded old-inventory fixture.
  Neither is substituted for final evidence. Run5's19 groups predate these
  fixes; malformed repeats and interrupted final3 remain non-acceptance
  evidence. The previously accepted compile refresh is not rerun.
- Sol3 log also records final HH/postkernel h4pedant and git diff --check
  success (lines12353 and12529). No additional build/test/probe was needed
  or run in this review. Only REVIEW_17 and isolated /tmp review evidence
  were written; no source/PROGRESS edits, agents, branches/worktrees, commits
  or merges. All reviewer-owned commands are terminal; no owned processes
  remain. Mandatory `-t --seq=upto-parallel` and complete HolyHammer execution
  remain parent-owned and are not claimed here.

Reviewed SHA-256 values (**SOURCE APPROVED**):

```text
5c4e3308fb7c8aa285212f89cd64e6781793ffd4ba9c38d0494e909d179bde0f  src/holyhammer/Holmakefile
50348afcd241c181d49bb1db0da84e8aee2a8da6032c84729642de599b40c316  src/holyhammer/hhLearnSession.sig
7d091216645bbd6576b14c1b81d1a566f59c60020425c6a511bce6cc8f0b1206  src/holyhammer/hhLearnSession.sml
c57eb1f6eb0a827f2aafddcc682d1a73d0306fe176dd8fd32506bfc5d85b390c  src/holyhammer/hhLearnSessionProbe.sml
646ce3334e9e39d78e57bd46240ce588b6f0e1fe610e09320cee4b028f941051  src/holyhammer/selftest.sml
a73553cb5472119ce54386338d7e5985f5c6e92551d3207b5a8d57631b198dfc  src/postkernel/Theory.sig
1bb4a7c9043975f8476f49a055a798670c61bd168e7fb87190be2b3046ac0374  src/postkernel/Theory.sml
```


## Parent acceptance gate and landing — 2026-09-08

After the fourth Astra review ended with SOURCE APPROVED, the parent ran
`bin/build -t --seq=tools/sequences/upto-parallel` on unchanged approved source.
The command exited 0 at 19:54:41 UTC after starting at 19:18:52. The fresh full
HolyHammer log records 2,125 passing checks, including all 19 new Task17 groups.
All seven hashes in `/tmp/task17-approved-source.json` still matched afterward.
Exact evidence is `/tmp/task17-parent-final-status.json`, the matching
`-broad.log`, and `-holyhammer-selftest.log`. No new failure or source edit
required another review. Main commit `ebe5e8461` landed before tracking updates.
All Task17 acceptance criteria are satisfied; no open review issue remains.
