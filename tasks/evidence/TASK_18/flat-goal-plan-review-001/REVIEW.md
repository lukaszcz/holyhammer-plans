# Independent flat goal planner review

Result: PASS for the bounded source change and its recorded functional
evidence. No correctness, completeness, resource-accounting, or
maintainability finding requiring a change was identified.

This is not a performance acceptance or TASK18 completion result. The
unchanged PLAN_31 and TASK18 performance gates still apply. No new native
test, build, profile, corpus walk, or benchmark was run for this review.

## Reviewed identities and scope

- Product worktree: `MAIN/.agent-files/task18-flat-goal-plan`, where MAIN is
  `/home/lukasz/work/HOL/worktrees/holyhammer`.
- Product commit: `f2123472bbf30a9d3515ec5ed521f082c2f13582`.
- Selective seam: `fcb80b87de`, parented on origin/develop `4412c61b66`.
- Semantic basis: `75ae7a30b9de7f8336c00af716e818ff4d772a13`.
- Frozen SOURCE manifest SHA256:
  `b94bce53b7b4b7a8dbd84d5427f06792dc5f1386dfc3f0db10ad298f2e9c78d3`.
- Frozen actual test stage: `/tmp/hh-delta-codec-test.arGZ0Yd0`.
- Final retained evidence: `MAIN/.agent-files/tasks/evidence/TASK_18/`
  `flat-goal-plan-001/`, including HANDOFF.json, RESULT.json, DESIGN.md,
  CHANGE.patch, PATHMAP.json, source, controls, staged text, and raw logs.
- Five changed paths: `src/holyhammer/hhLearnDelta.sml` and
  `src/holyhammer/delta-codec-test/{run.sh,length-inject.py,selftest.sml,`
  `reference/planned-materializer-75ae.sml}`.

Read the applicable root and holyhammer AGENTS instructions, the pertinent
PLAN_31_revised.md and TASK_18_learning_lifecycle.md requirements, and the
unchanged performance/retention scope in REFERENCE_REFRESH.md. Reviewed the
complete five-file delta against the seam and the relevant materializer,
parser, meter, cache, and lifetime integration paths. No source was edited.

Read-only hashing independently confirmed all five current source hashes
and the consumed staged hhLearnDelta.sml hash match SOURCE.json. The frozen
oracle is byte-for-byte the complete materializer function slice from both
the exact75ae semantic basis and the selective seam, before fixture-only
renaming/instrumentation.

The final outside-worktree HANDOFF/RESULT/DESIGN records were also read.
Read-only byte/hash verification passed for all three HANDOFF pins and every
retained PATHMAP entry. RESULT SHA256 is
`93f84389f470147be26ccd8250e62bf0554d5ab34dd764220a9b9512fac60545`;
CHANGE.patch SHA256 is
`88270b149c9fe9cdd9b2586e9a9e0b13b5d5cc08f9b5cb656b0cbf093dbbf54a`;
PATHMAP SHA256 is
`220201db3abb7f8fd404196d77ea5e01965d1b123b0cd35848e9abfffe99d0ff`.
The retained five-file patch is the integration unit; the sparse worktree's
unrelated AGENTS/CLAUDE overlays are excluded.

## Correctness and resource audit

- All constructors are covered: type Var/Oper and term Free/Bound/Const/
  Apply/Abs. Hypotheses precede the conclusion, repeated nodes reuse the
  current epoch's local ID, and retained nodes reverse into the same first
  use postorder. Arbitrary type argument arity retains arena-owned vectors.
- The shared walk preserves reserve/decimal/step/output-size ordering.
  goal_size disables both collectors, retaining no node/field/decimal list.
  Rendering and validation retain only global node IDs with already-read
  scalar payloads. There is no added term-table getter, wire reread,
  unmetered reader, or comparison-budget debit.
- Wire term constructors are reconstructed after the existing node fee.
  Only scalar fields cross child walks; arena type constructors/vectors are
  borrowed. The largest retained constructor, wrapper, pair, and forward
  plus reversed list cells fit the documented 128-byte bound within the
  unchanged fixed 192-byte node fee. Existing 96-byte field/hypothesis fees
  cover transient field text/list work. Plan data remains private to one
  goal call and does not escape into a cache or public API.
- Emission derives child IDs from the same live local-ID arrays. Its epoch
  and sequence checks reject stale maps. No other traversal occurs between
  plan completion and emission. The retained expected lengths are
  recomputed without another observable size callback; they have already
  passed the identical IntInf output bound during the walk.
- Per-node, nodes, hypothesis, and whole-goal size/output checks remain in
  the original sequence. The final buffer is allocated after complete
  length validation; every copy checks its available suffix, component ends
  are checked, and final position must equal the planned length. Positive
  lengths and monotonic positions prevent negative or overflowing bounds
  in this checked domain. Bound indices/local IDs are nonnegative in the
  reachable owned/wire inputs; signed feature values do not enter this
  canonical node grammar.
- The fixed 256-entry prefix table contains only input-independent decimal
  framing constants. Its fallback covers larger frames. String size and
  copyVec preserve embedded NUL/high bytes without terminator assumptions.
- Validation markers, later rendering, repeated rendering, memoized sizes,
  finish_goal metrics/release, and failed/interrupt retry publication rules
  retain the prior behavior. Interrupted attempts do not publish fresh
  text/length cache entries. No new public signature or runtime switch was
  added; frozen legacy implementations remain fixture-only.

## Recorded evidence audited

The owned evidence folder's codec-001.STARTED.json records a 300-second
timeout, the explicit task18-lifecycle HOLDIR/heap, and execution from /tmp.
codec-001.EXIT.json records actual returncode 0. The log contains 413 main
fixture OK results, including all four new planner cases. The separate
crc-save and crc-restart processes both have exit 0 and two OK checks each.

The four new checks compare the whole exact75ae materializer against the
new one, including returned bytes/outcomes, full emitted callback ledgers,
scratch/peak/work/expansion/output metrics, optional-index status, retries,
and context/namespace identity. Owned inputs exercise all constructors,
shared subgraphs, repeated and empty hypotheses, two goals, and decimal
boundaries. A parsed wire input supplies actual wire-backed getters. The
sequence exercises size, validation, rendering after validation, repeated
rendering, and validation after caching.

Caps cover explicit output/work limits, wide type/hypothesis scratch denial,
and optional-index eviction pressure/failure order. Wire interruption tests
cut first/middle/last occurrences of each observed callback kind and verify
matching retries and unchanged context. Prefix checks cover 0/1, decimal
width boundaries, 254/255/256/257, longer frames through 8193 bytes, and NUL
and high bytes. The existing independent old-renderer comparisons include
Int.maxInt and broader original fixture coverage.

These are bounded functional checks, not exhaustive interruption schedules
over all possible graphs. The existing type/depth/reference validation
remains outside this delta. Full integration and performance qualification
of the eventual combined candidate remain separate root-owned work.
