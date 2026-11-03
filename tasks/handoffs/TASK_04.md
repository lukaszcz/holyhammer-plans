# TASK_04 — baseline and immutable contract handoff

**Current status:** the historical runtime and some original fixed inputs are
unlocated; the completion and retention statements below describe that past
epoch. Current Task31 acceptance needs applicable verified evidence or fresh
qualified inputs and observations under the unchanged contract. The user has
waived recovery of unavailable historical artifacts as a prerequisite.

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
