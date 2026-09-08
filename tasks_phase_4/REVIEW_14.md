# TASK_14 independent Astra review

**Initial review: source approval withheld (all findings subsequently
resolved; final source approved below).** Reviewed shared HEAD
`4050531a69dd0815c35df3d357de377360f37773`, its actual tracked diff,
both untracked `hhLearnCache` module files, applicable AGENTS, TASK_14,
HANDOFF_14, the referenced plan and predecessor contracts. No repository
implementation/test edits, agents, branch/worktree, commits or PROGRESS edits.

## Concrete findings

1. **P1 — Resume accepts context-incompatible canonical rows.**
   `src/holyhammer/hhLearnBase.sml:501–529` omits current DB classification,
   definition status, aliases and dependency-resolution validation performed
   by `load` at 676–731. An isolated test rebinds the same fixture theorem
   with `DB.Def`, preserving statement, inventory position and theory
   revision: `generate` returns `Resumed`, zero extractions; `load` rejects
   the same artifact as `Stale "stored classification"`. The generator
   therefore reports success with obsolete training eligibility/count inputs.
   It also accepts a stored feature mode without requiring the generator's
   intended `true` mode (unlike `load:666`); internally valid constants-mode
   artifacts can pass its extractor/input comparisons against their own mode.
   Factor/reuse the existing Task10 row/inventory validation, retaining full
   closure and current extractor/input/witness checks without extracting
   features. **Criteria: A2, A3; plan §7.2; Task10 validation contract.**

2. **P1 — Distinct supported constants have identical compatibility keys.**
   `src/holyhammer/hhLearn.sml:71–101` uses `Real.toString` as the entire
   real-constant identity. Actual runtime test: `30.0` and
   `30.000000000000004` compare unequal, but both print `30.0`; otherwise
   identical `constants` records produce equal `constants_identity` strings.
   Changing a supported caller-supplied constant can thus reuse the same
   cache identity. Use an exact, round-trippable finite-real representation;
   keep the numerical constants unchanged. **Criterion: A2, plan §7.3.**

3. **P1 — An actual read interrupt becomes fresh cache publication.**
   `src/holyhammer/hhLearnCache.sml:608–621` catches every read exception as
   rejection. The isolated test interrupts a real worker blocked in the
   replaceable reader: `ensure` returns success and creates the derived file.
   New generator handlers at `hhLearnBase.sml:494,556` likewise convert
   interrupted canonical reads into acquisition/fallback attempts. Propagate
   interrupts before classifying read misses. Also use the existing
   interruption-safe resource-ownership pattern from `hhPosixFS.read_text`:
   `hhLearnCache.sml:535–555` currently leaves acquisition/cleanup unmasked
   and suppresses all close exceptions. **Criterion: A3 and explicit cache
   I/O interruption requirement.** The rebuild itself is correctly outside
   the read handler; ordinary publication failure is not accidentally retried.

4. **P2 — Rejected-read bytes are file-size estimates, not observed reads.**
   `src/holyhammer/hhLearnCache.sml:605–609` loses the reader's byte count on
   decoding/read failure and substitutes `OS.FileSys.fileSize`. An injected
   reader returns exactly three malformed bytes for a 100-byte pathname;
   `ensure` reports `bytes_read=100`. Other replaceable readers can have no
   backing file at all. Count successfully returned chunks through rejection;
   no estimate of unknowable partial OS I/O is needed. **Criterion: Task14
   instrumentation scope and explicit observed-byte requirement.**

5. **P2 — Failed derived publication discards completed-work metrics.**
   `src/holyhammer/hhLearnBase.sml:596–601`, with
   `hhLearnCache.sml:592–601`, replaces every failed attempt's metrics with
   `empty_metrics`. Replacing the derived target with a directory forces
   publication failure after canonical conversion: generation correctly
   returns `Failed` and zero canonical extractions, but reports zero string
   conversions and no rebuild reason. Carry known conversion/read/rebuild
   metrics through failure while preserving `Failed`; do not claim unknown
   written bytes. **Criteria: instrumentation scope, A3 partial-failure
   reporting and explicit failure-metrics requirement.**

6. **P3 — Redundant validation remains despite the explicit constraint.**
   `src/holyhammer/hhLearnCache.sml:516–517` asserts a fixed internal offset:
   successful reads always consume `8+4+4+4+8+40=68`. Remove that assertion;
   retain external payload-length/EOF validation. At 440–443, sorted strict
   increase already proves uniqueness, so sorting/deduplicating again and
   comparing lengths adds no validation. Document/observation uniqueness
   scans at 451–454 also duplicate their subsequent strict-order checks.
   Keep one necessary check per invariant (candidate identity uniqueness is
   still needed independently of ordinal order). **Criterion: user's explicit
   ban on purely defensive checks/redundant validation.**

## Coverage and limits

The fixed-width big-endian format, version/encoding tags, bounded lengths,
counts, SHA-1 integrity, exact EOF, key-field comparisons, actual exported
hash modulus and post-hash dedup are present. Hash/ranking constants did not
change. Generated and resumed canonical artifacts feed integer publication;
both the existing focused fixture and this isolated check exercise public
`generate` after derived removal and establish zero canonical extractions.

The document/candidate/observation rows are useful separable sparse unit
contributions with exact identities, complete premises and witness-policy
inputs, rather than baked-in priors or authoritative real weights. Task15
must select compatible canonical sources, deduplicate C/D/O and aliases,
check **all** premises against C before pure-logic filtering, and use V only
for ranking. Source owners need not be C. Incomplete source proofs are
absent from the binary observation projection but remain in authoritative
canonical evidence; composition must retain/use that evidence for later
admission, not treat the projected binary rows as a complete source store.
No heaps, pointers or theorem values are serialized. Assembled composition
and user-root session-cache placement belong to Task15; the unchanged
canonical loader does not write supplied installation roots. Derived
publication uses validated temporary files and atomic rename.

The new contribution test (`selftest.sml:9575–9579`) compares codec output
with its own conversion and only bounds observation count by one; it is
not independent evidence of the full learner count semantics. Fix regressions
should assert concrete canonical contribution/reference expectations, without
requiring Task15 assembled composition in this task.

## Exact evidence and remaining gate

Inspected the handoff's actual terminal focused log:
`/tmp/holyhammer-phase4-task14-review-focused-run.log`. It reaches all new
Task14 checks, Task09 checks and the concurrent base-generator test. Commands
from `src/holyhammer` were:

```sh
timeout 300 ../../bin/Holmake selftest.exe
env HHTASK14_FOCUSED=1 HOL4_HAMMER_DIR=/tmp/holyhammer-task14-review.71S4vy/state HOL4_SCRATCH=/tmp/holyhammer-task14-review.71S4vy/scratch timeout 180 ./selftest.exe
```

The handoff records both exit 0. Build log:
`/tmp/holyhammer-phase4-task14-review-focused-build.log`.
The restored-loader command was again
`timeout 300 ../../bin/Holmake selftest.exe`, with log
`/tmp/holyhammer-phase4-task14-final-restored-build.log`; loader generation
alone is **not** source typechecking or a completed executable harness run.

Independent bounded review check, from `/tmp/task14-astra-review`:

```sh
timeout 120 /home/lukasz/dev/HOL/worktrees/holyhammer/bin/Holmake --no_prereqs selftest.exe > /tmp/task14-astra-review/build.log 2>&1
env HOL4_HAMMER_DIR=/tmp/task14-astra-review/state HOL4_SCRATCH=/tmp/task14-astra-review/scratch timeout 120 ./selftest.exe > /tmp/task14-astra-review/run.log 2>&1
```

Both final commands reached terminal **exit 0**. The actual execution loads
and typechecks the affected modules and ends `ASTRA_BOUNDED_REVIEW_COMPLETE`.
The fixture and logs remain in that directory. These are isolated review
checks confirming findings, **not landed regression coverage**.

Final source/status evidence: `/tmp/task14-astra-review/final-check.log`.
All eleven source hashes match HANDOFF_14; relevant loaders are newer than
their sources. Removing only the new Task14 test block reproduces the entire
baseline `selftest.sml` byte-for-byte: **all baseline harness calls restored**.

**Pending parent gate, not a source defect or completed task:** after fixes
and source approval, run `bin/build -t --seq=tools/sequences/upto-parallel`
and the complete isolated HolyHammer executable harness on unchanged approved
source, both to terminal completion. Task14 landing awaits that gate.

## Astra rereview disposition — 2026-09-08

**SOURCE APPROVED on the eleven frozen HANDOFF_14 hashes.** R1–R6 and
C1 are resolved; no concrete source findings remain. The original findings
above are preserved as historical findings, superseded by this disposition.
Read updated FIXES_14/HANDOFF_14, task/plan and predecessor contracts,
applicable AGENTS, and `/tmp/holyhammer-phase4-task14-fix-decisions.md`.
Compared current source against the ordinary file copies in
`/tmp/task14-before-review/src`, verified their manifest hashes, and explicitly
inspected both new `hhLearnCache.sig` and `hhLearnCache.sml` files.

- **R1:** Both resume and load call the same captured row/inventory validator.
  Intended true mode, statement-consistent exact IDs, DB/definition/pure-logic
  classification, aliases/ordinals, raw and resolved/unresolved dependencies,
  current extractor/input/witness, complete revision closure and manifest
  binding remain checked. Input/witness validation extracts no features;
  valid canonical candidates avoid recapture. Derived failure stays outside
  canonical-candidate rejection/fallback handling.
- **R2:** GEN 17 real identities distinguish the reproduced adjacent values.
  Actual hash/ranking constants and framed key dimensions remain unchanged.
- **R3:** Cache, candidate-scan, manifest and outer generator handlers preserve
  original interrupts, including recursively wrapped IO.Io. Structured
  failure wraps only ordinary errors. Reader ownership transitions and close
  run masked; reads restore caller attributes; cleanup preserves primary
  failure and successful-read close failure propagates. Fresh independent
  generator cancellation evidence below closes the removed fixture's gap.
- **R4/R5:** The shared counted reader retains actual returned chunks through
  rejection. Ordinary publication failure retains completed conversions,
  observed reads and rebuild reason with Failed and the actual extraction
  count; it claims no unknown partial written bytes. Manifest-selected
  canonical strings survive a derived failure for a zero-extraction retry.
- **R6/C1:** Fixed header-offset and duplicate uniqueness scans are removed;
  external framing/order/reference checks and independent candidate-ID
  uniqueness remain. The landed fixture checks an exact `[0]` unit-df row,
  candidate/document/observation references, nonempty complete premises and
  both retry witnesses with all policy fields. Sparse unit contributions,
  canonical authority and Task15 composition/admission boundaries are intact.

Verified the final corrected observations in
`/tmp/task14-sol-fixes-terminal-evidence.log`, including the landed focused
run and fresh independent reproduction (1 classification-change extraction,
3 observed read bytes, 35 conversions and one failed rebuild reason). The old
`/tmp/task14-astra-review/run.log` remains historical defect evidence only.
The removed Sol FIFO/procfd attempt is not passing evidence and does not
establish a production failure.

New independent bounded `selftest.sml` evidence is under
`/tmp/task14-astra-rereview.vh5mu_6w`. From that directory:

```sh
timeout 120 /home/lukasz/dev/HOL/worktrees/holyhammer/bin/Holmake --no_prereqs selftest.exe > build2.log 2>&1
env TASK14_REVIEW_ROOT=/tmp/task14-astra-rereview.vh5mu_6w/run2 HOL4_HAMMER_DIR=/tmp/task14-astra-rereview.vh5mu_6w/run2/state HOL4_SCRATCH=/tmp/task14-astra-rereview.vh5mu_6w/run2/scratch timeout 150 ./selftest.exe > run2.log 2>&1
```

Both reached terminal **exit 0**. Each of integer-cache, canonical-artifact
and manifest reads had a confirmed second FIFO descriptor and a running
worker before actual Thread.interrupt. All three propagated interruption to
the public generator caller, released reader ownership, left the FIFO
unreplaced and preserved manifest bytes; the run ends
`ASTRA_R3_GENERATOR_REVIEW_COMPLETE`. This uses fresh fixture state and the
unchanged production modules, with no mocked generator. The earlier `run.log`
in this new directory records a harness-only reference to a private helper;
it is not passing evidence. The corrected harness uses ordinary TextIO.

`final-check.log` verifies all eleven baseline and frozen hashes, all 51
restored top-level harness calls, no focus guards, and byte equality with the
review baseline outside the two intentionally changed Task14 test sections.
No repository source edits, agents, branches/worktrees, commits, PROGRESS
changes or broad/full tests were made during this rereview.

**Pending parent gate, not a source finding or task completion:** run
`bin/build -t --seq=tools/sequences/upto-parallel` and the complete isolated
HolyHammer harness to terminal completion on this unchanged approved source.
The parent records that later validation separately, then lands main followed
by tracking commits. This disposition approves source only.

## Parent final validation — 2026-09-08

After Astra source approval, the parent ran
`bin/build -t --seq=tools/sequences/upto-parallel` to terminal exit 0
(09:43:53--09:59:27 UTC). The complete HolyHammer harness reached its final
open runtime inventory assertion and reported 1515 OK lines. All eleven
approved SHA-256 hashes remained unchanged; whitespace checks passed.
Evidence: `/tmp/task14-parent-final-status.json`,
`/tmp/task14-parent-final-broad.log`,
`/tmp/task14-parent-final-holyhammer-selftest.log`, and
`/tmp/task14-approved-source.json`. This is later parent validation, not an
additional Astra run. Task14 landed as main commit `3de8f6a80`; no findings
remain open.
