# TASK14 — verified foreground observation implementation

Landed in main commit `f35562d298`, based on `5057a051b5`. The changed product files are `src/holyhammer/README`,
`README-delta.md`, `README-nb.md`, `README-observations.md`, `hhLearnDelta.sig`,
`hhLearnDelta.sml`, `hhObservation.sig`, `hhObservation.sml`,
`hhObservationSelftest.sml`, `holyHammer.sig`, `holyHammer.sml`, `Holmakefile`,
`selftest.sml`, and new `observation-workflow/` and `observation-bench/`
fixtures. Historical commits fff4b72329 and 723c03278 were references, not
applied wholesale; current revision-registry and lineage semantics are retained.

Foreground `hh_observe_human` derives features, complete kernel dependencies,
original dependency count and definition eligibility. `hh_observe_saved` also
requires the named captured theorem to be pointer-identical; saved aliases
remain separate subjects and an authenticated saved baseline proof unions with
its baseline identity. The explicit synchronous `hh_learn` scan supplies
qualified binding names. `hh_observe_checked` accepts only the abstract
minimized/replayed `hhReconstruct.checked_result`. An unchecked ATP suggestion
is not a receipt. No observation hook starts a prover, worker, or file I/O.
Human theorems cannot introduce new oracle labels except the existing DISK_THM
policy. Verification/resolver failures reject without counts; Interrupt
propagates. `Accepted` is volatile, `Duplicate` merges provenance without
incrementing counts, and incompatible evidence remains inactive. Reset advances
the lineage epoch, revokes captures and clears active and inactive evidence.
All callers must serialize HOL/namespace mutation and publication.

Publication of a state and its lineage high-water mark is masked together
with `Thread_Attributes.uninterruptible`, analogous to `nb_set_delta`. The stale-state fence and exception
paths have public tests; interruption between those assignments was not directly
injected and the atomicity conclusion is source review of that primitive. The
ordinary kNN population and dependencies are unaffected. A changed learned
model projects onto the existing baseline on the next ranking.

[Evidence and exact commands](../evidence/TASK_14/current-001/README.md) include
expanded actual-entry tests, the independently qualified saved-baseline union
check, failure diagnostics and the fixed 8192-row growth run. The M run had
7.947/10.931 ms median/p95 observation updates, 0.393109 s next NB ranking,
changed NB and MeSh results, unchanged kNN, and passing limit/reset/stale
checks. The 279-theory fixed inputs and source/runtime identities are recorded
there; its input/source hash receipt was taken after the first checkpoint, and
its timing is engineering evidence only. The affected upto-parallel integration
passed, including the 961-second root suite and scheduler, NB and observation
fixtures, after correcting two retained staging failures described in evidence.
A final focused run also compares the actual ordinary kNN dependency resolver
before and after learning; this added test-only assertion passed.

The private task temporary files, fixture `.hol` directories and standalone
workflow executable were removed after testing. The 808 MiB integration upper
in `.agent-files/task14-integration-upper-001` is retained for reuse and
review; its layered runtime depends on predecessors listed in the evidence.
No other task runtime or historical artifact was cleaned. Independent review findings were resolved; TASK15 is next. No persistence or final performance claim is made.

Review correction: `observation-selftest.log` now explicitly depends on the
observation, public API, delta, reconstruction and NB-data source/signature
files. The actual Holmake no-action graph schedules no work at baseline and
schedules this target after each of ten separate source/signature timestamp
changes; see `evidence/TASK_14/current-001/invalidation/`. This is a build-rule
change only, after the retained passing tests; no product code changed.
