# Independent rank review — preliminary

Status: source review passes; one accepted test coverage finding awaits its
fixture fix and an actual narrow test receipt. This is not integration or
TASK18 performance acceptance.

Reviewed the four-file product delta at `0b9ab4d4357ac30d47a09d27e4d71d83c8bb4741`
against the frozen `e39a5f1cc9` seam of lifecycle `de95f9e463`. Review was
read-only for product files. AGENTS/CLAUDE working overlays are excluded.
No builds, native tests, performance runs, framework runs or corpus walks
were launched by this reviewer.

## Finding requiring closure

The new strict derivation-cap case in
`src/holyhammer/delta-codec-test/selftest.sml:5329` exercises only index-work
exhaustion: `test_checked_rank_budget` enables `test_identity_rank_cut`, and
the injector seals only the V2Syntax meter's index limit at `ranks-before`.
It therefore does not verify comparison-work or comparison-scan exhaustion
inside the newly added rank derivation. Generic comparator guard tests and
the later stamp comparison-work test cover other execution boundaries.

Fix: extend the private rank-cut selector to force each of index-work,
comparison-work and comparison-scan exhaustion immediately before rank
derivation. For each, require its exact `Resource` cause, compact admission
(`chosen=1`), exact owned-fee cleanup, and a successful retry with exact Text
baseline bytes. The root accepted this finding and dispatched the fix to
the implementation owner. Preserve this initial epoch and run the changed
fixture under a new frozen epoch. No product defect was found in propagation:
all three guard exceptions leave through the prepare cleanup, without
selecting the Text fallback after exhaustion.

## Source findings

No other defect found in the reviewed delta.

- Bottom-up merge sort orders the actual canonical strings through the
  existing metered comparator. The spare array receives monotonically
  assigned ranks; adjacent equal strings receive equal ranks. Empty and
  singleton domains are valid. Pairwise rank order therefore agrees with
  exact canonical byte order, independent of source IDs or hashes.
- Same-owner comparisons retain the prior reflexive shortcut and debit a
  comparison step for distinct IDs before comparing immutable vector ranks.
  Cross-owner and Text comparisons continue through exact canonical bytes.
  The opaque public signature exposes no rank or owner constructors.
- Let `Q=32+8N`. Admission uses retained `F=8192+2Q`, sorting temporary
  `T=2Q`, and `F+max(P+T,R+P)` against remaining scratch. The actual masked
  optional reservation prepays `F+T` before rank effects. The rank result
  contains one vector; two arrays remain confined to the derivation callee.
  After that callee returns, the masked publication/refund updates retain F
  and return T before checked rows allocate.
- The masked mutable receipt tracks the full prepaid charge before the
  sort refund and only the retained charge afterward. Close is idempotent.
  Interrupted/failing rank work unwinds the callee before cleanup releases
  its fee. Owner/row failure cleanup covers the remaining retained fee.
- Optional denial precedes derivation. Admitted derivation does not catch
  resource exhaustion and cannot fall back after consuming guarded work.
- Parser limits imply `N <= 8192*21+8192 = 180224`. Rank values are at most
  `N-1`, pass width is at most 262144, and all new offsets, doubling and
  `8192+4*(32+8N)` fee arithmetic fit signed 31-bit integers. The combined
  admission expression uses IntInf.
- No new storage access, theory trust, kernel/prover behavior, persistence
  policy, lazy learned work, method selection or public API is introduced.
  The rank vector is derived during restore. This review does not establish
  the still-open TASK18 engineering latency gates.

## Existing actual evidence read

Read `RESULT.json`, `HANDOFF.json`, the primitive STARTED/EXIT receipts,
codec log tail and child exit/log tails in this directory. The primitive
codec receipt records exit 0; RESULT reports 406 codec checks. The log shows
all four new rank assertions passing. Save/reload children each exit 0 and
carry all four COMPACT/CRC restart completion markers. Those results apply
to the initial frozen source, not the pending fixture extension.

The retained and working `hhLearnDelta.sml` both hash to
`52d6475a9de17850a89104db4dd8bcfeb8e24b1bb13222512b3374f4cee808f7`.
The actual codec log hash matches RESULT:
`deb3d408fe6b75cbf0802477a60677dca7b15dd6cd5e155d2c09d6df285aa740`.
The reviewer also ran four-file `git diff --check` successfully before the
owner's pending fixture fix.

Final approval awaits review of the bounded fixture fix and its actual
narrow test receipt. The historical 483/512 latency failure remains a
failure; this source review claims no performance qualification or final
TASK18 acceptance.
