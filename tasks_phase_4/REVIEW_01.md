# TASK_01 review

Final disposition after fix review: **R1 and R2 resolved; TASK_01 may land.**
No new findings or unresolved review blockers. The original findings below
are retained as review history; see the final follow-up assessment.

Reviewed the complete working diff against HEAD `c492c3909`, including the
untracked `src/1/snapshot-selftest.sml`, TASK_01, HANDOFF_01, the relevant
Phase 4 plan sections, and the repository instructions. No production
files were changed. No branches, worktrees, commits, or task-status changes
were made.

## Findings

### R1 — Low: captured optional DB lookup can raise during dash resolution

Location: `src/postkernel/DB.sml:548–550` (exception boundary at line 561).

`lookup_in` computes `norm_thyname_in context Thy` outside `Lib.total`.
For a supplied context with `Context.current_thy context = NONE`, querying
`{Thy = "-", Name = "anything"}` raises `HOL_ERR` from
`Theory.current_theory_in`. The foreground `DB.lookup` wraps the entire
`thm_class` call, including current-theory resolution, and returns `NONE`
for that same situation. Such contexts can be captured at initialization.
`Context.map_current_thy` exists in the prekernel interface but is absent
from the sealed `FinalContext` interface; initialization capture is the
public reproducer used by the regression test.
This is an edge-case inconsistency in an otherwise optional lookup API.

Put normalization inside the protected lookup, ideally factoring the
shared implementation so the foreground and captured paths cannot drift.
Add a small assertion that dash lookup in a context without a current
theory returns `NONE`. This finding is established by source inspection;
I did not run a separate executable reproducer.

### R2 — Low: document the decoder purity requirement for captured deltas

Location: `src/parse/AncestryData.sig:8–10` and `:45–49`, implementation
`src/parse/AncestryData.sml:284–288`.

The new supplied-context `get_deltas_in` executes the arbitrary `sexps.dec`
function passed to `fullmake` on every read. The interface describes the
new fields as reading the supplied immutable context but does not state
that this guarantee also requires the decoder to be pure and independent
of live state. For example, a decoder that consults `DB.lookup` can return
different values for the same captured delta after a live binding changes.
Avoiding merge/update callbacks does not itself establish decoder purity.

Document that clients using `get_deltas_in` must supply a pure decoder
that does not consult the live context or mutate state, and that the
generic value fields must contain immutable data. This is a contract
clarification, not a request to redesign generic ancestry storage. The
concrete TASK_01 clients inspected here satisfy the decoder requirement:
ThmSetData decodes raw names before using `DB.lookup_in`, and TypeBase's
`fromSEXP` reconstructs records from the captured values without live
lookup or update callbacks.

## Acceptance assessment

1. Substantially met. DB bindings, theory/hash/metadata, graph construction,
   term membership, and the concrete classification readers consistently
   use the supplied context. The edge case in R1 and the generic contract
   wording in R2 should be resolved. I found no remaining captured merge
   that replays foreground callbacks, or definition presentation reader
   that reconstructs constants through the live signature.
2. Met at the task's required category level. The fixture checks retained
   and later DB bindings including dash resolution and deletion, linked
   revision/hash/parents/metadata, graph membership, both ThmSetData
   exporter forms, definition names, an actual TypeBase value change,
   term membership, concurrent mutation, and reads after restore. It uses
   bounded predicate waits and propagates worker exceptions. It does not
   directly exercise every new convenience reader or an induction-store
   registration; those are coverage limits, not additional blockers.
3. Supported by final build evidence under both kernels. The separate
   Poly/ML fixture is integrated through Holmake's `all` and selftest-log
   targets. Moscow ML filters out its object from default targets; the
   Poly thread API therefore does not enter the portable selftest source.
   Moscow ML execution itself was not validated here.

The supplied data is sufficient for later classification consumers:
captured theorem-set deltas and definition names, stored per-theory and
global TypeBase data, and DB class metadata are available. Later consumers
must implement captured selection/merge logic without invoking live
TypeBase update machinery, and check freshness at live-use boundaries.
Neither implementation belongs in TASK_01.

## Validation reviewed

- `/tmp/task01-expk-final5.log`: `boolTheory` and
  `coreboolSupportTheory` were regenerated; the new fixture ran and passed
  in 6 seconds; the sequence ends with `Hol built successfully.`
- `/tmp/task01-std-final3.log`: the same theory data was regenerated; the
  fixture ran and passed in 7 seconds; the sequence ends successfully.
  Both logs include `src/1/selftest.log` and HolyHammer's selftest.
- Inspected the current `src/1/snapshot-selftest.log`: fixture reached
  `OK`; the deletion warning is expected from removing the test binding.
- Ran `git diff --check`: passed.
- Parent supplied fresh evidence that
  `tools/h4pedant/h4pedant src/prekernel src/postkernel src/parse src/1`
  passed with no findings, recorded in
  `/tmp/holyhammer-phase4-task01-pedant.log` and HANDOFF_01.
- Inspected Holmake's `DEFAULT_TARGETS` definition to check the conditional
  fixture exclusion and reviewed the owner-slot and decoder call paths.

No expensive full build was repeated during review. No inference or
serialization changes were found. No high- or medium-severity defects
were identified; the two low-severity findings above are for parent
validation and resolution before landing.

## Final follow-up assessment

Reviewed FIXES_01, the updated HANDOFF_01, the factored DB lookup helper,
the AncestryData signature contracts, and the updated snapshot fixture.

- **R1 resolved.** `thm_class_from` performs normalization in its body,
  after receiving the final theorem-name argument. Consequently
  `DB.lookup_in` invokes the supplied-context normalizer within
  `Lib.total`. Exact matching uses the normalized `thy` directly, with no
  second live normalization. The foreground path shares this helper and
  preserves its lookup, case filtering, uniqueness, and error behavior.
  The regression captures `no_current` before `new_theory`, explicitly
  asserts `Context.current_thy no_current = NONE`, and checks dash lookup
  returns `NONE` after a foreground current theory has been established.
- **R2 resolved.** Both the `fullresult` and `fullmake` contracts now
  specify decoder purity, independence from the live context, and the
  immutability requirement for captured generic data. The fullresult
  contract also explicitly excludes state mutation by the decoder.
- **No new findings.** The corrections do not add live reads to the
  captured path or change callback execution, serialization, kernel
  interfaces, or fixture target selection.

Validation for the correction: FIXES_01 and the parent confirm that the
focused snapshot fixture and mandatory standard kernel/library sequence
passed, together with h4pedant. I independently reran `git diff --check`
and inspected the current snapshot fixture log, which ends in `OK`.
The prior standard/experimental API and fixture evidence remains relevant;
the experimental kernel was not rerun after these shared helper and
documentation corrections. No kernel signatures changed in the correction.

All three TASK_01 acceptance criteria are satisfied to the scope and
validation limits recorded above. Both findings are closed and the task
may land. This review does not itself commit changes or mark task status.
