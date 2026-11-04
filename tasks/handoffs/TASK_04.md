# TASK_04 — baseline and immutable contract handoff

**Current epoch:** profile005 reference qualification, six exploratory rows,
and the checked nonempty-state workload were independently reviewed. The
associated tooling landed in main commit `c5b9c88ac`; the raw evidence is
retained separately under the nested `.agent-files/tasks/evidence/TASK_04/`.
Historical bytes not found are not a prerequisite under the user's waiver;
historical timings and cohort counts apply only to their recorded identities.

## Fixed contract

The existing `tasks/evidence/TASK_04/CONTRACT.md` and `contract-v1.json` remain
normative. For each method/state, require candidate median AND empirical p95
at most 1.10 times its matched natural-public-kNN reference, separately for
parent cold, charged post-load cold and each goal's warm public boundary.
Parse positive finite raw seconds as Decimal at precision 50; even-n median
averages the two middle observations, and p95 is the one-indexed sorted element
`ceil(95*n/100)` without interpolation, epsilon or trimming. Final normal
state matrix remains E/R/G/M = 0/1,024/4,096/8,192, four methods, 24 fresh
processes per candidate arm balanced over eight first-goal rotations, and 20
warm rounds per goal per process = 480 warm calls per goal/arm. All pairwise
reference-block validity and per-goal cold/warm guards remain in force. The
six rows below are an initial screen, not the final matrix or a tail guarantee.
The source-identical natural public path is the end-to-end reference; the
explicit TSV path is a diagnostic, not an inflated warm denominator.

## Current reference and qualification

Current profile005 is a separately predeclared workload, not a reconstruction
of the historical corpus: 279 ordered requested theories, eight ordered goals
at limit 128, fresh `Task04Qualification` context, 29,773 raw bindings,
27,946 admitted candidates, 1,600 same-sequent distinct-binding groups and zero
stale bindings. Full ordered natural/matched audits agree byte-for-byte at
SHA256 `b2bb819b08734fa0d72466dafa7323b45bbf33148bc24e81d4e716a381ea187d`.
The matched TSV is SHA256
`e1fcdcc3fac3b70d07cbc2a3bbe6d0748767689799e9b0bf30f57a710c10d7e0`.
`reference-entry-production-freeze-001/`, `baseline-exact-entry-run-002/`,
`baseline-bootstrap-trace-run-003/` and `baseline-provider-trace-run-004/`
retain the frozen inputs, 4096 MiB actual-entry checks and separate startup/
provider trace. The latter checks 279 provider resolutions and 1,002 source
callback occurrences, but was not tracing the unmodified timing process;
its source/runtime equivalence and audit evidence constrain that inference.
The actual equal-score heap comparison is inferred from deterministic
source-equivalent replay with identical inputs and machine-real environment,
not claimed as direct instrumentation of the live comparator.

The fixed 32-row executable router at commit `2282ba959`,
`tools/task04-reference/dispatch.py` in the task04 build worktree, was tested
with injected callables (`fixed-dispatch-tests-001/`); it establishes routing
primitives, not 32 executed HOL selector calls. Full 279-theory/eight-goal
kNN parity is separate. Bounded current-product MePo/MeSh/NB oracle evidence is
in `current-product-oracle-run-007/`; independently preserved historical fixture
sources are in [preserved non-kNN oracle sources](../evidence/TASK_04/profile005-preserved-nonknn-oracles-001/MANIFEST.json). Their bounded scope
is not full current-product or state parity. Full real 32-row dispatch and
method/state semantic comparisons remain required by their implementation and
final-certification tasks.

## Six initial reference observations

The independently reviewed frozen schedule is natural 000–002, then matched
000–002, with five real warm rounds per goal in each fresh process. Each row
has its raw events, full audit, resource/clock/owner controls, sealed receipt
and no automatic retry under `baseline-observations-001/`. The observation
supervisor authority is SHA256
`9e301a15947a3c3198249ef3afcc29ed02f8bb4062be1c00ea6fdb285b078e0b`.
The following values come from the independently reviewed
[baseline analysis report](../evidence/TASK_04/baseline-analysis-002/REPORT.md)
and its exact Decimal
[analysis data](../evidence/TASK_04/baseline-analysis-002/ANALYSIS.json). They
do not assert final acceptance.

| Diagnostic | Natural median | Matched TSV median |
| --- | ---: | ---: |
| Parent process to first result | 37.079 s | 35.999 s |
| Theory load and attachment | 27.242 s | 28.899 s |
| Post-load to first result | 2.466 s | 0.424 s |
| First-call setup component | 2.288 s | 0.319 s |
| Eight-goal batch | 0.711 s | 3.042 s |

Per-goal warm medians span about 0.055–0.117 s natural and 0.365–0.419 s
matched. These rows demonstrate real setup differences: TSV attachment includes
pre-extracted data and matched warm calls rebuild frequencies, so neither its
shorter post-load interval nor its slower warm interval is a substitute for
natural end-to-end semantics. Exact per-goal observations, exploratory p95,
noise and additional component/RSS/I/O findings belong in the reviewed
aggregation, not an inference from this abbreviated table. Times are for this
runtime and observation epoch only.

The actual TASK04 min-heap/4096 MiB clock probe (`baseline-clock-probe-run-001/`)
observed the pinned CLOCK_MONOTONIC wrapper continue through an artificial
process-local +100-second realtime shift. It does not change the system clock,
prove all possible clock failures, or calibrate this runtime's per-call clock
cost. Whole-process resource figures include the post-selection audit; `/proc`
I/O counters are cumulative, GNU time filesystem I/O is in blocks, and
per-component RSS and a scoring/dependency split are not separately established.
OS caches and unrelated host interference remain unknown.

The retained provider's `bin/hol` SHA256 is
`4cf5b16f290c822bfd0c0cfbea56684665a617173c2ce95d3d361fa48e9abfe5`,
`bin/hol.state.min` is
`891f0614087b58c64ceaac176f004b598ce089c99c1fc725391fb9866e6037bc`,
and the actual adapter `driver.py` is
`9b0d5e9ba700dc915385ad9eb758a43d9c7f9a6019027ae625aa346a4e929274`
(source commit `5d02403f8`). The plans bind the rest of the runtime and
provider graph; do not infer portability from these three hashes alone.

## Current nonempty semantic workload

The HOL exporter supplies the checked/fresh/fit assertions. Its
[current state completion receipt](../evidence/TASK_04/profile005-state-run-004/COMPLETED.json) (SHA256
`1b173f7a152b73cc78b58d0e4220468dc9b58b90d4b17b08fa00186f3f94b7ce`)
retains the untimed current-profile realization of the unchanged v1 checked
LIST_CONJ recipe: 11,869 eligible source facts, 8,513 ordered attempts and the
first 8,192 structurally fresh checked observations. `validated.json` has
SHA256 `0410e715058dd7b1d574b329a14335d6d04481fa186f01397d2ef23afa5cb536`;
`prefix-0.json`, `prefix-1024.json`, `prefix-4096.json` and `prefix-8192.json`
freeze the ordered E/R/G/M inputs. The largest prefix has 870,500 feature
occurrences, 75,600 premise occurrences, 9,575,993 feature-premise incidences
and 8,525 distinct premises; per-observation features range 9–395 and premises
2–20. These are the new epoch's counts, not the historical counts.

The HOL exporter supplies the kernel-checked/fresh/fit assertions; the
independent Python validation checks input-byte binding, eligibility arithmetic,
attempt order, cyclic support, dimensions and prefixes. Printed goals are
diagnostic text, not a portable canonical serialization. The v1 128 MiB
semantic UTF-8 limit remains binding, but this diagnostic JSON's size does not
prove a future learned representation's payload. TASK10/14 must reconstruct
and check these fixed records, define/count the actual semantic payload, prove
supported inputs fit, and test transactional at/over-limit behavior; they may
not silently prune or choose easier records after seeing results.

## Exact retained workflow

All paths below are local retained identities, not claims of portable relocation.
Keep the provider runtime and its source/heap/loader closure intact until a
reviewed preservation or rebuild replaces it. The independently reviewed
[baseline analysis](../evidence/TASK_04/baseline-analysis-002/REPORT.md) checks
all six sealed rows. The verifier below repeats complete three-row checks for
each arm, including every supervisor seal and driver receipt, executes the two
`--max-rows 0` driver resumes, and compares retained artifacts before and after.
Its output directory must be new; the recorded closure invocation uses
`$E/baseline-resume-workflow-003`. That invocation passed and was
independently reviewed; its [completion receipt](../evidence/TASK_04/baseline-resume-workflow-003/COMPLETED.json)
and [source postcheck](../evidence/TASK_04/baseline-resume-postcheck-001/RESULT.json)
retain the zero-new-row outcome and unchanged artifact identities. A new
invocation must choose a fresh, previously nonexistent output directory.

```sh
E=/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/tasks/evidence/TASK_04
PYTHONDONTWRITEBYTECODE=1 /usr/bin/python3.12 -B \
  "$E/baseline-resume-runner-003/run.py" --zero-new-rows \
  --output /tmp/task04-resume-NEW
```

The verifier records the exact driver commands and executes them from the
retained provider adapter directory. The individual `--max-rows 0` driver
commands are deliberately not the sole completeness check: they cannot launch
new samples, but would accept a partial set without the verifier's six-seal
check. The verifier rechecks resource headroom before running and retains its
command, status and before/after artifact hashes.

The accepted 600-second child timeout, 4096 MiB maxheap/one GC thread,
>=8 GiB effective memory and >=4 GiB outside-heap headroom apply. The separate
720-second whole-driver bound includes validation and may stop a child early;
such an event is a retained failure. Do not overlap agent-controlled trials,
builds or bulk work. Preserve source/runtime/clock/inputs, all six raw rows and
failed prelaunch attempts; changes or partial rows require a new reviewed
epoch, never overwriting or silently replacing an observation. Next tasks retain
independent prover preservation and real selector/state integration obligations.

## Historical handoff

**Complete: all TASK_04 acceptance criteria pass.** No replacement kernel,
learning representation or persistence-format design was implemented. No final
replacement or historical experiment acceptance is claimed. TASK_05 is next.

## Commit / references / retention

Landing commit containing this handoff on `task04-baseline-contract` (PR target:
develop). Branch base is actual origin/develop
`cccaa27d7099cbadc886983020cbe745db7793f3`, selectively incorporating accepted
TASK_01–03 as dd0eeb8c0, df83b841f, 3c21b3280, d152ce53b, 469a1c5c6.
It is not based on main or the stopped implementation.

- Source landing checkout `B=/tmp/holyhammer-task04-baseline`.
- Accepted pinned built runtime `W=/tmp/holyhammer-task03-reference`
  (423ba83de), source-clean; ordinary theory build expanded, kernel unchanged.
- Immutable raw root `E=/tmp/holyhammer-task04-evidence`.
- Fixed root `R=/tmp/holyhammer-task30-streaming-preparation-20261014/.phase4-preflight/final-serial`.
- Actual ordinary staged entry: `E/pinned/sigobj/selftest`;
  `E/pinned/staging.json` gives complete provenance.

Keep B/W/E and the original fixed inputs. E retains failed compatibility
attempts, successful receipts/audits, exact candidates and semantic state
fixture. No old worktree/store/input/outcome/checkpoint/worker was changed or
cleaned. No active task-owned process remains. Task-owned incomplete staging
is retained as failure provenance; Python bytecode caches are expendable.

## Immutable contract — usable summary

[CONTRACT.md](../evidence/TASK_04/CONTRACT.md) and
[contract-v1.json](../evidence/TASK_04/contract-v1.json) are normative v1.
JSON SHA256:
`6ca7588b8266ead959713b946a8aee34a81da6f1c3768adbbe05a98fd2640d04`.
[contract.sha256](../evidence/TASK_04/contract.sha256) seals the readable
contract, numerical manifest, arithmetic and state-construction recipe.
No owner sign-off is required. Freeze predates replacement implementation.
Never relax v1 after seeing replacement results.

- **<=1.10x matched kNN median AND empirical p95**, separately per method
  kNN/MePo/NB-MaSh/MeSh and state, at parent cold, charged post-load cold and
  warm public boundaries. Method-specific work done during loading is also
  charged to post-load first result; moving work cannot hide it.
- Reference is the **natural public develop path on exact matched inputs**.
  Natural and explicit matched audits agree exactly. TSV frequency rebuilding
  makes its warm calls artificially slow; do NOT use that adapter denominator.
- Same original eight goals, limit 128, 279 requested theories, actual 284
  ancestors, fresh empty ReferenceContext, true-feature schema, ordinary deps,
  **27,587 exact admitted rows in original order**. Preserve real nonlexical
  score-heap ties and aliases; no coercion for agreement. Mismatch blocks
  matched certification until semantics are resolved.
- Final **24 fresh/arm**, three for each of eight cyclic first-goal rotations;
  pooled cold and every first-goal group's median/p95 must pass (n=3 per-goal
  cold p95=max, not tail evidence). **20 warm rounds/process = 480 actual
  calls per selected goal/arm**; every goal passes separately.
- Normal states **E=0, R=1,024, G=4,096, M=8,192** verified human observations.
  All four methods/states: 384 candidate processes + 24 shared reference =
  408 before explicitly justified identical-arm sharing. Cold observations
  include reusable warm calls; no duplicate warm matrix merely for TASK_25.
- Median is the middle value/mean of two middles; p95 is sorted one-indexed
  element ceil(95*n/100), no interpolation. Use Decimal raw-value arithmetic
  from contract_math.py; C <= 1.10*R, no subtraction, rounding or epsilon.
- Reference-only three blocks of eight bracket candidates. Every block pair:
  cold and per-goal warm median max/min <=1.05, p95 <=1.10; each first-goal
  reference cold range max/min <=1.10. No slow-success trimming. Invalid epoch
  is retained, not passed; at most one full new epoch after observed conditions
  improve, never retry solely for candidate failure. Failures/interruptions,
  identity or resource/clock changes invalidate; restart never replaces rows.
- One GC thread, **effective 4096 MiB heap**, >=8 GiB observed effective memory
  limit, >=4 GiB outside-heap headroom. Fresh process, OS/filesystem caches
  unknown; no host census/exclusivity/cache flush required. Serial controlled
  trials/builds/bulk work. Timeout 600s. Final forecast **5.7–8h**, ~42 GB raw
  evidence plus 4 GiB working free space, or >=12 GB with lossless completed
  audit compression and original/compressed hashes. TASK_23 repins actual
  runtime/remaining counts/cost, not numerical rules.

State construction, fixed before any replacement result:
`E/learning-workload.json` SHA256 is recorded in the numerical manifest.
Qualify admitted-order real human sources using preserved definition/userdef,
raw dependency-count <=20, complete resolution and pure-logic rules; exclude
query bindings. Source dependency count fixes support size 2–20. Consecutive
cyclic supports produce actual checked anonymous LIST_CONJ proofs with real
goal features; reject ordinary/previous structural goals and dimension overflow,
then use fixed prefixes. These genuinely additional observations are not merely
ordinary-proof rescans. See STATE_CORRECTION.md and state-fixture/selftest.sml.
Max fixture has 9,568,327 feature-premise incidences and 8,525 distinct premises.
Limits include inactive evidence/provenance: 8,192 observations/documents,
512 features, 128 premises and 4,096 incidences/observation, 16,777,216 total
incidences, 128 MiB semantic payload, learned increment <=8,192. Beyond bounds:
explicit transactional Limit rejection, preserve prior state, no silent pruning
or unbounded-growth guarantee. This is a semantic workload, not a file format.
Targeted update/reset/save/restart/corruption/context/incompatibility cases and
R/G/M operation timings remain explicit successor obligations (§5).

The **old artifact-specific four-condition/80-run and ten-second protocol is
superseded, not passed**; old TASK_32 remains paused at its exact original epoch.

## Measured facts and acceptance evidence

[REPORT.md](../evidence/TASK_04/REPORT.md) gives full methodology, failures,
boundaries, raw paths, outputs/populations, metric limitations and coverage.
[coverage.json](../evidence/TASK_04/coverage.json) passes closure checks.

- Natural first, then matched, then repeated natural: three fresh each, five
  real warm rounds/goal/process. Declared noise extension: three natural fresh,
  twenty rounds/process. Total **9 natural + 3 matched processes**, 948 public
  calls (840 warm); per goal 90 natural/15 matched warm observations.
- Natural initial median: parent first **18.6530s**, explicit load **15.3071s**,
  post-load first **2.3035s**, first setup **2.2016s**, eight-goal batch **.6877s**.
  Warm medians **.0532–.1134s**. Long-series per-goal p95s ~.0834–.1473s.
  Natural whole-process RSS ~1.55–1.93 GiB, including post-timing full audit.
- Exact admitted/raw/ranking/weight audits are byte-identical across all twelve
  full-profile processes: SHA256
  `7da77c6b4d4ab01f8ad88faa09008035a6a980dbd8fa2d91e59280cc44b6f480`.
  29,376 raw facts; 1,567 alias groups; 196 namespace facts, all saved aliases;
  no stale facts or repeated admitted names. Exact rankings and aliases are
  also committed compactly, not just checksums.
- TSV adapter load is ~.87s longer but post-load first ~.824s (pre-extracted
  features); warm setup ~.308s versus natural ~.0124s. Same scoring/outputs,
  different setup work. Those costs are exposed, not used to inflate a budget.
- Short warm p95 shifts up to 1.41x across small series, while medians drift
  <5%; no absolute noise allowance is supported. Final larger counts and
  reference-only controls address reliability without loosening 1.10x.
- Full compatible ordinary theory build and seven rebuilt fixtures pass.
  Existing kernel/library broad -t pass reused; no kernel edit invalidates it.
  Staged selftest: 12 assertions pass; Python driver: 5 tests pass; arithmetic/
  state-prefix oracle: 2 pass; additional-state SML: 3 assertions pass;
  README fixture freeze/run/restart/live workflow
  passes. First receipts unchanged. Independent measurement/contract audit
  finds no critical gap. Pedant, whitespace/diff and closure identities pass.
- All compatibility/port failures are retained, never counted as samples.
  Per-component RSS and scoring-versus-dependency split unsupported; /proc I/O
  snapshots and GNU time RSS/block-I/O have stated limitations.

These are baseline/reference/semantic observations, **zero final replacement
samples**. Reuse unchanged semantic/build coverage; new final runtime/schedule/
states/control blocks require new timing evidence, not an automatic broad
rebuild. Actual acceptance blockers: none for TASK_04.

## Reference commands (no raw-log reread needed)

```sh
B=/tmp/holyhammer-task04-baseline
W=/tmp/holyhammer-task03-reference
E=/tmp/holyhammer-task04-evidence
R=/tmp/holyhammer-task30-streaming-preparation-20261014/.phase4-preflight/final-serial
cd "$B/src/AI/machine_learning/reference"
# Verify/resume original completed full natural plan; no observations replaced.
python3 driver.py run --plan "$E/natural-plan-v5/plan.json" \
  --output "$E/natural-runs-v5"
# New independent reproduction; output paths must not already exist.
python3 driver.py freeze --runtime "$W" --fixed-root "$R" \
  --profile fixed --arm natural-develop --paths "$E/pinned/paths.txt" \
  --entry-module "$E/pinned/sigobj/selftest" --samples 3 --warm 20 \
  --maxheap-mib 4096 --timeout 600 --output /tmp/task04-new-plan
python3 driver.py run --plan /tmp/task04-new-plan/plan.json \
  --output /tmp/task04-new-runs
# Explicit diagnostic: same freeze with --arm matched-candidate and
# --candidates "$E/natural-candidates.tsv" (new plan/output dirs).
python3 "$B/.agent-files/tasks/evidence/TASK_04/check_acceptance.py"
```

Do not relocate existing plans or edit consumed sources/runtime. Original
natural-plan-v5, matched-plan, repeat-plan, noise-plan have committed identity
copies; execute originals or freeze anew. Next: TASK_05 selective independent
prover/translation port, then TASK_06 and direct kNN. This task does not absorb
those implementations or authorize old effectiveness experiments.
