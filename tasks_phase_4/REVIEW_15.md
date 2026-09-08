# TASK_15 independent source review

**Disposition: SOURCE NOT APPROVED.** Seven actionable findings remain.
Fix all seven and rerun focused evidence before requesting source approval.
The later parent-only broad build and full HolyHammer harness are separate
validation gates, not missing implementation work. This review does not claim
Task15 has landed.

Reviewed the current checkout on 2026-09-08: TASK_15, HANDOFF_15, the referenced
Phase 4 sections (1–4, 5.3, 6.3, 7.3, 12.1–12.2), TASK_07/10/13/14 contracts,
the full actual tracked diff, both new untracked hhLearnAssemble source files,
and relevant unchanged merge/model/storage code. All ten handoff source hashes
match. No implementation/test source or PROGRESS edits, agents, commits,
branches, worktrees, merges, broad builds, or full harness runs were made.
Independent probe sources and state are under `/tmp`.
Applicable root and `src/holyhammer/AGENTS.md` instructions were checked: new
modules have signatures/build dependencies, the kernel reconstruction invariant
and public hammer entry points are untouched, and tests use selftest loaders
plus actual terminal execution. The user explicitly reserves broad/full checks
for the parent and forbids editing repository tests to isolate a section.

1. **R15-1 — High: valid base/delta alias unions cannot compose.**
   `src/holyhammer/hhLearnAssemble.sml:277` and `:357`.
   `hhLearnData.merge_fact_record` (`hhLearnData.sml:1115`) unions base and
   delta aliases in order. The composer instead requires the entire merged
   candidate row, including its alias list, to equal one individual source
   row. A base alias list plus a distinct delta alias list therefore has no
   matching row. A fresh probe added only a delta alias to a captured fixture
   fact: `hhLearnBase.load`, canonical training, and `validate_model` succeeded;
   assembly raised `active candidate has no matching source contribution`.
   This violates acceptance 1 for valid canonical evidence.
   **Fix:** compose candidate metadata with the established ordered alias
   union and delta-precedence rules, then compare full identities/statements,
   documents, ordinals, aliases, and pure-logic metadata against the active
   canonical result. Do not merely remove alias validation. Add a regression
   with different base/delta aliases, representative ordering, one prior,
   canonical/composed/reloaded equality, and unchanged human dependency order.

2. **R15-2 — High: whole-bucket delta filtering disagrees with canonical
   per-record activation.**
   `src/holyhammer/hhLearnAssemble.sml:342`.
   `merge_evidence` activates individual feature variants and premise scopes
   (`hhLearnData.sml:1193` onward); the new contribution path additionally
   discards an entire compatibility bucket with `compatibility_applies`.
   An active local source-proof document in a bucket with an extra, irrelevant
   compatibility witness remains in the loader's canonical view but loses its
   integer contribution. The final admission probe validated the canonical
   model and then reproduced `active document has no integer contribution`.
   **Fix:** use the same per-record active projection as canonical merging for
   delta conversion/composition, preserving retained history separately.
   Add mixed/broader compatibility-bucket coverage with active and inactive
   records, including a source owner outside C; assert exact D/IDF and reload
   equality. Do not change the existing pure merge semantics to accommodate
   this extra filter.

3. **R15-3 — Medium: contribution validation failures abort instead of
   rebuilding disposable caches.**
   `src/holyhammer/hhLearnAssemble.sml:206`, `:351`, and `:362`.
   Reads accept a structurally valid artifact with the expected key. Later
   canonical metadata checks raise outside the read/rebuild recovery path.
   The final probe wrote a correctly framed, integrity-valid integer artifact
   with its expected key and an incorrect candidate alias. Assembly emitted
   `active candidate has no matching source contribution`; it did not reject
   that cache and retry from the intact canonical artifact. This is distinct
   from R15-1: this input cache really is invalid. Task14/15 make derived
   artifacts disposable and require rejected caches to rebuild.
   **Fix:** attribute semantic contribution rejection to its source and rebuild
   that source from canonical records (in memory for read-only access), then
   recompose. Preserve ordinary publication failure reporting, actual byte/
   conversion diagnostics, and interrupt propagation. Add a regression for
   integrity-valid but canonically inconsistent candidate/observation metadata;
   verify canonical equality, a rejection diagnostic, and subsequent reuse.
   Avoid an unconditional canonical feature rehash on successful hits.

4. **R15-4 — Medium: the failed-rename cleanup fix is at the wrong shared
   boundary.**
   `src/holyhammer/hhLearnCache.sml:780`; underlying defect at
   `src/holyhammer/hhPosixFS.sml:77`.
   The handler inside `(rename; sync_path ... handle ...)` covers only the
   sync expression. The cache wrapper now removes its temporary after a
   rename failure, and the final cache publication checks pass. Direct users
   of the shared adapter still leak the temporary, including base artifact/
   manifest publication and store recovery-artifact publication. A direct
   fresh probe using an existing directory as the rename target reported
   `shared atomic rename failure=true temporary remains=true`.
   **Fix:** put cleanup around the complete rename-and-sync sequence in
   `hhPosixFS.atomic_publish`, and remove the redundant cache-level workaround.
   Preserve the original ordinary exception or interrupt after cleanup; do
   not swallow it or introduce a new publication layer. Add direct adapter
   regression coverage for failed rename and cleanup/interrupt propagation,
   retaining the cache retry test. The existing defect predates this diff,
   but the new Task15 cleanup workaround specifically addresses it and should
   complete that fix at its established abstraction boundary.

5. **R15-5 — Medium: miss models publish a constant source identity.**
   `src/holyhammer/hhLearnAssemble.sml:370`, compared with `:413` and `:434`.
   Rebuilds use `{source = "assembled-miss", ...}` while restores use the
   assembled key digest. Thus distinct views/generations/policies all expose
   the same model source identity on misses, and the same logical model changes
   identity on its next cache hit. The probe printed miss `assembled-miss`
   versus hit `2490aa7a0fb954227b12677b870d36eea19088ff`. This defeats the
   source identity exposed for immutable model/context caching by TASK_07 and
   plan 6.3, even though the disk-cache key itself is complete.
   **Fix:** pass the already computed exact-key-derived metadata into the miss
   construction too. Preserve the pure model's existing incremental generation
   semantics. Test identical model identities across miss/hit and different
   source identities across different assembled keys.

6. **R15-6 — Medium: read-only access ignores valid user per-theory caches.**
   `src/holyhammer/hhLearnAssemble.sml:189`–`:194`.
   `from_user` immediately converts canonical strings under `CacheReadOnly`;
   it never reads `user_path`. This affects missing/rejected installation
   integer data and captured live sources even after a writable request has
   populated valid derived user data. The probe removed installation integer
   data, rebuilt the user source cache, then requested another assembled view
   through a read-only handle: diagnostics reported 35 conversions. Its one
   hit was the delta cache; the existing base cache was ignored.
   **Fix:** probe and validate the user source artifact for either access mode,
   using read-only conversion only after an actual miss/rejection. Reuse the
   existing read logic without a new cache abstraction. Test an unseen view
   with a missing installation integer file and a valid user source cache:
   zero conversions, accurate source-hit/byte metrics, equal model, no writes.

7. **R15-7 — Medium: landed coverage still does not test active distinct
   proof contributions through the main reload/retraction path.**
   `src/holyhammer/selftest.sml:154`, `:176`, `:183`, `:265`, and `:324`.
   The primary fixture loads only the child theory: the fresh probe measured
   **one observation, zero active observations, candidate totals `[1000]`**.
   Its duplicated source/direct proof cannot exercise a training contribution;
   removing/reinserting it does not test nonzero T/S retraction. The semantic
   corruption check now flips any first row, so it passes by changing an
   inactive row to active; it does not establish that active cached proof
   contributions are restored correctly. The separate two-theory fixture
   genuinely has four active observations and totals
   `[1000,1000,1001,1001,1001]`, but the repository test only compares its first
   composition with a constructor sharing the counting implementation. It
   neither reloads that model nor asserts these exact counts. No Task15 fixture
   establishes two distinct proofs of one document contributing twice while
   repeated equal proofs contribute once.
   **Fix:** land explicit nontrivial N/df/T/S/reference assertions for two
   distinct complete proofs sharing a document, plus duplicate source/direct
   witnesses; cover source composition, assembled reload, active-state
   corruption, and decrement/reinsertion on the restored model. Include a
   missing complete premise before pure-logic filtering and a restricted V;
   compare nonempty-goal score parts/rankings and reconstructed IDF weights.
   Extend restored-count rejection coverage to invalid sparse counts and exact
   references. Add nonempty committed-store assembly coverage (generation/
   epoch changes and a committed prefix with incomplete tail); the current
   explicit-store tests cover only a missing empty store. These are focused
   acceptance gaps, not a request for the deferred full parent harness.

The reviewed implementation does meaningfully consume Task14 integer feature
rows: `compose_documents` supplies them to `train_nb_from_integer_views` for
both document frequencies and prior/proof counts. Canonical candidate and
observation rows validate composition metadata; successful assembled hits
restore counts without reading or rehashing per-theory feature rows. Shared
counting preserves the prior, complete-premise membership before pure-logic
projection, and separate V semantics. Restore reconstructs real IDF, exact
observation/reverse/reference indexes, and invokes the pure validator. Full key
comparisons include source/view/V, revisions, variants, hash/modulus, schemas,
policy/constants, epoch, and committed generation. The ordinal-span correction
preserves one global inventory order. Raw human dependency order and ranking
constants are unchanged; no production `Context.restore` was introduced.
Incomplete source evidence and owners outside C remain representable. The
findings above concern real composition/reuse/publication defects and focused
coverage; no additional defensive layers are requested.

| Acceptance criterion | Review result |
| --- | --- |
| 1. Canonical, composed, restored agreement and unique C/D/O/priors | Blocked by R15-1, R15-2, and R15-7; ordinary focused equality and independently checked active reload pass. |
| 2. Generation/epoch/policy/hash/variant invalidation; historical IDF exclusion | Existing focused checks pass; R15-2, R15-5, and R15-7 prevent complete source approval. |
| 3. Read-only installation, derived removal, atomic publication | Existing focused cache tests pass; R15-3, R15-4, and R15-6 remain. |

Concrete verification evidence (2026-09-08):

- Fresh independent directory: `/tmp/holyhammer-review15-eioqxmrw`.
  `timeout 120 <repo>/bin/Holmake --no_prereqs selftest.exe` produced loaders;
  actual `env HOL4_HAMMER_DIR=<dir>/state HOL4_SCRATCH=<dir>/scratch
  timeout 180 ./selftest.exe` exited **0**. `run.log` contains all **13 new
  Task15 assertions plus the pre-existing grammar assertion**, all OK, and
  the R15-1/4/5/6/7 probe observations quoted above. The probe copies the
  complete Task15 portion into a separate `/tmp/selftest.sml`; repository
  test source was not shortened or edited.
- Fresh final admission run: the same Holmake command in
  `/tmp/holyhammer-review15-eioqxmrw/admission`, followed by
  `HOL4_HAMMER_DIR=<dir>/state-final HOL4_SCRATCH=<dir>/scratch-final
  timeout 180 ./selftest.exe`, exited **0**. `admission/run-final.log`
  contains all original focused assertions, R15-2/3 reproductions, and an
  independent successful **AssembledHit** with four active observations and
  the exact totals above, equal to canonical integer model counts. An initial
  probe-only static error (`publish` is private) is retained in
  `admission/run.log`; it is not passing evidence. The final probe uses the
  public binary encoder to write its deliberately invalid temporary cache.
- `/tmp/holyhammer-review15-eioqxmrw/io/run.log`: actual bounded executable
  exited **0** after its separate Holmake loader command. Three assertions
  pass: assembled reader closes and propagates an injected interrupt;
  assembled probe preserves an ordinary read failure and exactly three bytes
  read; validated-temporary cleanup preserves an injected interrupt and removes
  the file. These do not claim direct asynchronous rename-interrupt coverage.
- Historical audit: `/tmp/holyhammer-task15-focused-run.log` records the
  separate missing-cache-path fixture-order failure;
  `/tmp/holyhammer-task15-debug2-run.log` explicitly reports
  `semantic=false status=not-run`;
  `/tmp/holyhammer-task15-focused-final-run.log` fails temporary cleanup.
  None is passing evidence. The author's later
  `/tmp/holyhammer-task15-final-focused-run.log` really passes the focused
  assertions, but does not repair R15-7's inactive primary fixture.
- `tools/h4pedant/h4pedant src/holyhammer` and `git diff --check` both pass.
  Removing exactly the Task15 insertion from current `selftest.sml` yields
  byte-for-byte HEAD selftest source; there is no HHTASK15/FOCUSED guard.
  Thus all prior full-harness calls are restored. The ten frozen source hashes
  match HANDOFF_15 before and after review; a wider hash snapshot is retained
  at `/tmp/holyhammer-review15-eioqxmrw/source-hashes.json`.
- Every review-launched executable session returned a terminal exit status;
  none timed out or remains running. No probe spawned a prover or subprocess
  worker beyond the bounded loader/runtime and synchronous fixture utilities.
  Process verification is limited to this session's processes; the sandbox's
  PID namespace does not expose unrelated host processes.

**Source approval remains withheld pending R15-1 through R15-7.** After fixes,
source approval must identify the new unchanged files before the parent records
its separately authorized mandatory broad/full validation.

## Final independent fix-phase rereview — 2026-09-08

**Disposition: SOURCE NOT APPROVED.** R15-1 through R15-6 are resolved.
R15-7 has one remaining landed-assertion gap, specified below. New R15-8
reproduces the parent's reported-work concern. These are the complete
remaining actionable findings from this rereview; the earlier seven-item
disposition above is historical. No model/count/ranking disagreement was
observed in the final independent probes.

Reviewed the entire actual diff against
`3de8f6a8042a96e628b61c5e4c02543f81b0c8c0`, including both untracked
`hhLearnAssemble` module files and the shared `hhPosixFS` change. Read all
original R15-1..R15-7 findings, final FIXES_15/HANDOFF_15, TASK_15,
TASK_07/10/13/14 and the Task14 handoff contract, the applicable Phase 4
plan sections, both applicable AGENTS files, and
`/tmp/holyhammer-phase4-task15-fix-decisions.md`. All eleven frozen hashes
in HANDOFF_15 and `/tmp/task15-fixes-source.json` match before and after
the independent runs. This review makes no implementation/test-source,
PROGRESS, branch/worktree, agent, merge, or commit changes.

### Finding resolutions

| Finding | Final source assessment and evidence |
| --- | --- |
| R15-1 | Resolved. `validate_metadata_against_canonical` compares each artifact's complete represented candidate/document/observation/witness metadata with its own canonical projection. `assemble_loaded` uses `merge_evidence` for global metadata and checks exact equality with the loader's active evidence. Cached integer document rows still supply materialization. The landed alias regression passes. An additional independent probe changes the delta alias, ordinal to 999, and ordered human dependencies; canonical, composed and actually reloaded counts agree, and the final metadata has the canonical ordered alias union and delta precedence. |
| R15-2 | Resolved. `build_from_sources` obtains delta input from `merged_active (merge_evidence activation {base = [], delta = ...})`. There is no whole-bucket compatibility filter. The active fixture has a nonapplicable broader envelope, individually active records, inactive history, and a source owner outside C. Exact counts/IDF and reload pass; returned history remains the original global merge history. |
| R15-3 | Resolved for source-attributed rejection/rebuild/reuse. Both candidate-alias and observation-witness corruption are integrity-valid but fail their own canonical metadata checks, rebuild from canonical data, and subsequently reuse integer data. The single-source failure test retains installation bytes and rejection reason through user publication failure. Counted-reader close/interrupt probes pass. Valid source hits call metadata validation without `aiLib.hash_string` conversion; assembled hits restore integers without source-cache reads. Cross-source failure accumulation is the separate R15-8 below. |
| R15-4 | Resolved. The handler now encloses the entire rename-and-sync sequence at `hhPosixFS.atomic_publish:77`; the redundant cache cleanup layer is gone. The landed real directory-target rename failure removes its temporary. Independent deterministic rename/sync ordinary-failure and interrupt probes preserve the original cause and remove the temporary; sync probes also verify that the actual rename already published the complete target. See the precise injection boundary below. |
| R15-5 | Resolved. `assemble_loaded:358` computes one model metadata record with the full key digest and passes it to both restoration and miss training. Landed miss/hit identity equality and distinct epoch/generation/view-key identities pass. Incremental identity generation remains owned by the pure learner. |
| R15-6 | Resolved. Read-only access probes and validates the user source cache before memory conversion. The missing-installation/unseen-view regression passes with zero conversions, one source hit, positive bytes read, zero writes, equal counts, and no assembled file. Shared counted reads preserve installation fallback reasons and bytes. |
| R15-7 | Substantially resolved, with the numeric score-comparison assertion gap below. The added active fixture supplements the original inactive primary fixture; it does not retroactively make the original fixture active. It has two active distinct proofs over one document, a repeated equal source/direct proof, exact N/df/T/S/references and IDF, actual assembled reload, active-state corruption, invalid sparse counts and exact references, nonzero restored retraction/reinsertion, missing complete C membership with pure-logic premises, restricted nonempty V, and nonempty query ranking. The real committed-store fixture writes nonempty evidence, reads a committed prefix with incomplete tail, reloads, and advances generation/epoch through reset. All landed assertions pass independently. |

The active fixture's concrete values are N=5, df(shared)=3,
df(proof)=1, T(a)=1002, T(b)=1001, T(pure)=1000;
S(a,proof)=2, S(b,proof)=1, shared-feature counts 1002/1001,
and self-prior feature counts 1000. Candidate document references are
1 each and the shared proof document has 4 references. IDF is
ln(5/3) for shared and ln(5) for proof. Removing the distinct [a,b]
observation from the restored model reduces T to 1001/1000 and proof
frequencies to 1/absent; reinsertion restores the exact integer snapshot.
The incomplete observation remains inactive with an empty effective
projection. Restricted V returns only b without changing D. The independent
nonempty query ranks a, b, pure, in that order.

### Remaining actionable findings

1. **R15-7, remaining coverage — Medium: compare numeric score parts.**
   `src/holyhammer/selftest.sml:921`–`:931` calculates nonempty scores and
   compares rankings, but its only score-parts assertions are
   `Option.isSome`. A wrong numeric result can satisfy those assertions;
   the label “active reload preserves scores” overstates what is checked.
   The original finding explicitly requested comparison of score parts.
   **Required change:** use the existing real tolerance to compare
   `prior`, `positive`, `absent`, `negative`, and `total` for the nonempty
   query across canonical training, composition and actual assembled
   reload. The current fixture is sufficient; no new model abstraction or
   scoring change is needed. The independent probe already performs this
   comparison for a/b/pure, including reinsertion, and passes. Land that
   meaningful assertion rather than relying on the temporary review probe.

2. **R15-8 — Medium: a later source failure discards earlier completed work.**
   `src/holyhammer/hhLearnAssemble.sml:303`–`:315` still uses
   `map (read_source cache) sources`, then `read_delta`, and aggregates
   metrics only after both finish. A later `CacheFailure` therefore
   escapes with only that operation's metrics, even though earlier sources
   were read, converted, or successfully published. The installation-to-user
   prefix fix at `read_user` addresses only one source's fallback.

   Independent ordinary-failure reproduction uses two real generated
   theory sources. Both installation integer files contain exactly three
   invalid bytes. The first user cache is rebuilt and successfully
   published; the second user cache target is an existing directory, causing
   `SysErr ("Is a directory", SOME EISDIR)` during atomic publication.
   Canonical validation of the earlier published artifact succeeds.

   | Real completed work | Reported `CacheFailure.metrics` |
   | --- | --- |
   | 55 conversions (20 earlier + 35 later) | 35 conversions |
   | 6 installation bytes read | 3 bytes read |
   | 337,952 bytes successfully published for the earlier source | 0 bytes written |
   | Four source/path rebuild reasons | Only the later source's two reasons |

   A second request reuses that valid earlier user artifact before the
   same later failure: one actual earlier cache hit and at least 337,958
   bytes read are reported as **zero hits and three bytes**. These are
   observed operations, not estimates of partial or unacknowledged writes.
   The failure cause itself is correctly preserved.

   **Required change:** accumulate completed source metrics as reads finish
   and prefix a later source or delta `CacheFailure` with the already
   completed metrics exactly once, preserving its original cause and
   interrupt behavior. Add a bounded regression for later ordinary failure
   after earlier known work, checking conversions, hits, bytes and attributed
   reasons. The same accumulation must cover `read_delta` failure after
   source success. Reuse `add_metrics`; this requires no defensive input
   validation, new cache abstraction, or change to model semantics.

### Final independent terminal evidence

Fresh evidence directory: `/tmp/holyhammer-rereview15-u1hm9h2a`.
No historical review directories, hashes, scripts or failed logs were
overwritten or relabelled. The initial source snapshot remains
`/tmp/task15-before-review-source.json`; the initial independent evidence
remains `/tmp/holyhammer-review15-eioqxmrw`, including its
`source-hashes.json`. The original successful focused evidence was
13 Task15 checks plus grammar, not 14 Task15 checks. The parent's stalled
wrapper attempt remains a failed recording attempt as described in
`/tmp/task15-parent-wrapper-note.md`; the later plain redirected parent
run contains 25 OK lines and `TASK15_RUN_RC=0`.

Each independent directory below has its own `selftest.sml`, `Holmakefile`,
`build.log` and `run.log`. Loader command, executed sequentially:

```text
timeout 120 /home/lukasz/dev/HOL/worktrees/holyhammer/bin/Holmake \
  --no_prereqs selftest.exe
```

- **Root evidence directory:** loader exit **0**; actual
  `env HOL4_HAMMER_DIR=<dir>/state HOL4_SCRATCH=<dir>/scratch
  timeout 180 ./selftest.exe` exit **0**, all **24 Task15 checks plus
  grammar = 25 OK lines**. The source is an isolated copy of the complete
  frozen Task15 section, with explicit fixture module dependencies.
- **`probes/`:** loader exit **0**; the same isolated runtime command with
  that directory's own state/scratch and timeout 180 exits **0**. Its log
  explicitly marks both R15-8 observations **REPRODUCED**; these are passing
  defect-reproduction assertions, not claims that the metrics contract
  passes. It also passes full canonical alias/ordinal/human-order precedence,
  all numeric score-parts comparisons on miss/hit/reinsertion, and the five
  landed active-fixture assertions. There are **10 OK lines**, including
  grammar, and the concrete values above.
- **`io/`:** loader exit **0**; isolated executable with timeout 90 exits
  **0**, **8 OK lines**. Checks cover assembled-reader interrupt/close,
  exact three-byte ordinary read failure, validated-temporary interrupt
  cleanup, four rename/sync ordinary-failure/interrupt cases, and integer
  probe interrupt/close. The four atomic boundary cases compile the exact
  unchanged `hhPosixFS.sml` body under local test-only OS/Posix bindings
  that inject at rename or fsync. They exercise actual temporary cleanup
  and actual rename before the injected sync failure; they do not claim
  asynchronous signal timing or crash-durability coverage.

Every review-owned loader/runtime session returned terminal exit 0 before
the next build or probe-source preparation. No overlapping builds, source
edits during tests, SML piped into `bin/hol`, broad build, full harness run,
or external prover run occurred. Holmake success alone is not counted as
runtime evidence.

`git diff --check HEAD` and `tools/h4pedant/h4pedant src/holyhammer` exit
**0** with empty logs in the fresh evidence directory. Removing exactly
the Task15 insertion from final `selftest.sml` reproduces HEAD byte-for-byte;
all original full-harness flow is restored. Before/after hash checks and
terminal outcomes are retained in `source-hashes.json`,
`final-source-hashes.json`, `audit.txt` and `terminal-evidence.txt` there.

**Source approval is withheld only for the remaining R15-7 assertion and
R15-8 metrics defect.** After these are resolved and unchanged source is
approved, the parent owns the mandatory broad/full gate. That deferred
gate is not a source finding and a successful unchanged-source parent
build does not require a separate evidence-only Astra pass.

## Independent final R15-7/R15-8 approval — 2026-09-08

**Disposition: SOURCE APPROVED.** R15-7 and R15-8 are resolved. The
preceding rereview's resolved disposition for R15-1 through R15-6 is
preserved; no new regression or actionable source finding was identified.
This appended disposition supersedes the historical withheld verdicts above.

Read the latest REVIEW_15, FIXES_15, HANDOFF_15, TASK_15, relevant Phase 4
plan sections and predecessor contracts, root and HolyHammer AGENTS, and
`/tmp/holyhammer-phase4-task15-final-fix-decisions.md`. Read Sol's actual
final response at `/tmp/task15-sol-final-fixes-final.md`, which identifies
the second final-fix run. Compared all eleven ordinary file copies under
`/tmp/task15-final-fix-before/src` against their adjacent manifest and
`/tmp/task15-fixes-source.json`: both historical hash sets match exactly.
Only `hhLearnAssemble.sml` and `selftest.sml` changed since that rereview.
Inspected those complete changes, both assembled-module files, and the
complete task diff's relevant learner, cache, base-loader, publication,
signature and build interactions. The other nine files remain byte-identical
to the previously reviewed sources.

### Resolutions

- **R15-7 resolved.** `selftest.sml:1108` uses the existing
  `task15_real_close` tolerance, absolute difference below 1e-10, for
  `prior`, `positive`, `absent`, `negative`, and `total`. Each field is
  compared for a/b/pure against canonical training in the composed,
  actually assembled-reloaded, and reinstated models. Rankings also agree
  exactly across those models. The enclosing assertion requires an actual
  `AssembledHit`; restored retraction/reinsertion and exact counts remain
  checked. `nb_scores` uses the same score-parts total. No scoring code,
  constants, query semantics, or model policy changed in this fix phase.
- **R15-8 resolved.** `hhLearnAssemble.sml:303` adds one small local helper
  around the existing reads, reusing `add_metrics`. Each successful source
  contributes immutable accumulated metrics. The handler encloses only
  that read, so recursion cannot prefix earlier work repeatedly. Delta
  uses the same helper after all sources. Both handlers preserve the
  original cause. At `:402`, the enclosing rebuild adds the known
  assembled read/rejection exactly once to a source/delta failure; the
  assembled publication failure uses the same accumulated failure metrics.
  Only completed publications contribute written bytes. Successful result
  fields still separate assembled and source metrics. Raw interrupts are
  not matched by the new `CacheFailure` handlers. There is no new cache
  abstraction, defensive validation layer, signature, or model change.
- **Landed failure coverage passes.** The three new real-artifact checks
  at `selftest.sml:183` cover earlier conversion/publication, an earlier
  cache hit/read, and delta failure after successful source reads. They
  compare every metrics field and ordered path-labelled reasons, require
  the original EISDIR cause, and validate the earlier published artifact.
  The final source-failure fixture really writes a three-byte malformed
  assembled artifact and retains its rejection/read metrics in both
  failures. All prior Task15 assertions remain and pass independently.

### Terminal evidence and independent probes

Fresh evidence root: `/tmp/holyhammer-final-review15-xrbgcecb`.
Historical evidence, source copies, hashes, and failed logs were not
overwritten or relabelled.

- Sol's **final** actual runtime log is
  `/tmp/holyhammer-task15-finalfix2.fOyH55/run.log`: 27 Task15 checks plus
  grammar, **28 OK**, terminal `TASK15_RUN2_RC=0`. The final focused and
  restored loader logs end with `TASK15_BUILD2_RC=0` and
  `TASK15_RESTORED_BUILD2_RC=0`. The earlier NeQshv run is historical and
  does not establish execution of the strengthened final fixture.
- Independent root `selftest.sml` copies the complete final Task15 prefix
  and adds explicit fixture module dependencies. `build2.log` records
  loader exit **0**; actual `run.log` records **28 OK** and terminal
  `FOCUSED_RUN_RC=0` on fresh state/scratch.
- Independent `probes/build2.log` records loader exit **0**;
  `probes/run2.log` records eight additional independent checks plus
  grammar, **9 OK**, terminal `PROBE_RUN2_RC=0`. These checks compile the
  exact final assembled-module body under a local cache binding, changing
  only its structure name. Ordinary reads/publications use real artifacts.
  The binding injects an actual `Interrupt` at the reader factory for a
  later source and for delta; both propagate as the original constructor
  after verified earlier successes. A separately labelled sentinel
  `CacheFailure` preserves an exception's reference payload identity and
  all exact prefixed metrics. This is deterministic boundary injection,
  not an asynchronous-signal or crash-durability claim.
- Additional real-artifact probes retain exactly three prior assembled
  bytes/rejection on delta failure, then remove the failing directory and
  verify successful rebuilt diagnostics remain separate. Actual assembled
  reload reports empty source metrics and the exact assembled byte count.

Concrete independent metrics (ordered reasons are also compared exactly):

| Operation | Conversions | Hits | Bytes read | Completed bytes written | Reasons |
| --- | ---: | ---: | ---: | ---: | ---: |
| Later source failure after earlier publication | 55 | 0 | 9 | 337952 | 5 |
| Later source failure after earlier hit | 35 | 1 | 337961 | 0 | 4 |
| Delta failure after two source hits and assembled rejection | 35 | 2 | 477730 | 0 | 2 |
| Successful retry, source metrics only | 35 | 2 | 477727 | 109691 | 1 |

The successful retry separately reports three assembled bytes read and a
completed assembled publication. The extra three bytes therefore survive
failure without contaminating successful source diagnostics.

Commands in each independent directory used plain redirection:

```text
timeout 120 <repo>/bin/Holmake --no_prereqs selftest.exe
env HOL4_HAMMER_DIR=<dir>/state HOL4_SCRATCH=<dir>/scratch \
  timeout 240 ./selftest.exe
```

The corrected probe used its own `state2`/`scratch2` and timeout 180.
Initial setup mistakes remain explicitly failed evidence: root `build.log`
exited 1 before test files existed because preparation used the wrong cwd;
`probes/run.log` exited 1 for an undeclared isolated signature. The corrected
probe includes the exact signature, and its initial source is preserved as
`probes/selftest-initial.sml`. No failed loader or runtime is counted as a
pass. Every owned session returned a terminal result before subsequent
builds or probe changes; no owned session remains active.

### Approved source and restoration

All eleven hashes in the final HANDOFF and
`/tmp/holyhammer-task15-finalfix2-sourcehashes.sha256` match the actual
restored source before and after independent validation. Complete approval
snapshots are `source-hashes.json` and `final-source-hashes.json` in the
fresh evidence root. The two changed files have these approved SHA-256s:

```text
fdedaf0ecd7541baa853bc1efcc279bbab5820f6e986ffbc1c909164796be9f2  src/holyhammer/hhLearnAssemble.sml
731f32804bdc62c0585edc184d0f3ff575ebe89d1caa5087ae4ca74c4e89ac78  src/holyhammer/selftest.sml
```

Removing exactly the Task15 insertion, including its separator newlines,
reproduces HEAD's complete `selftest.sml` byte-for-byte. No temporary exit
or focused guard remains. Independent `git diff --check HEAD` and
`tools/h4pedant/h4pedant src/holyhammer` both exit **0** with empty logs.
Audit details and every terminal disposition are retained in `audit.txt`
and `terminal-evidence.txt`.

This review changed only REVIEW_15.md in the repositories. No implementation
or repository-test source edits, agents, branches/worktrees, commits,
PROGRESS edits, broad builds, or full harness runs were made.

**SOURCE APPROVED for all eleven frozen files.** The parent now owns the
mandatory broad/full HolyHammer gates on this unchanged approved source,
records that later evidence separately, and commits both repositories.
A successful later parent build requires no additional evidence-only review.

## Parent landing record — 2026-09-08

Main commit `d54614864`. After the source approval above, the parent ran
`bin/build -t --seq=tools/sequences/upto-parallel` on unchanged source:
exit **0**, 13:03:11–13:25:08 UTC, full HolyHammer **1,596 OK** lines,
final open-runtime-inventory assertion reached. All eleven approved hashes
matched afterward and `git diff --check` passed. Logs and status are
`/tmp/task15-parent-final-{broad.log,holyhammer-selftest.log,status.json}`.
This is later parent validation, separate from the independent source review.
