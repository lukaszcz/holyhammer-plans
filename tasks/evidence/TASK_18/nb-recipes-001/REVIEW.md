# Independent review — NB exact recipe classes

PASS. No actionable correctness finding remains.

Reviewed repair `a5f86ce14f71a6bd08018b247aeb49ffdc81ca8a` against selective
seam `acf737b21a3c4908ec9f60d1fd7dd65e97212060` in the retained
`task18-nb-recipes` worktree. Review was bounded source/receipt inspection;
no native execution, profiling, corpus walk or performance acceptance run.
The four-file patch SHA256 is
`90ea145a69d58c62009eeb545c32e48e06c3d3ffc9d44d0f551c20c26f41af64`.

Exact recipe identity compares total plus every ordered integer key/count
cell. Word hashes only select transient buckets: equal hashes do not imply
equality. Resizing retains entries and their private class-number refs;
class IDs are assigned in first original-row occurrence order. Constructor
rows have matching key/count lengths; opaque public types cannot introduce
malformed compiled vectors. Forced hash collisions test different totals
and counts as well as equal recipes.

Interning is justified by the existing coefficient formulas: total and the
ordered count cells determine prior, positive and unweighted negative
coefficients exactly. Seed records are immutable and independent of DF.
Attachment first completes the original callbacks, count additions and
proof corrections in existing shards, then partitions completed rows.
Baseline coefficients may be reused only after full recipe equality; every
used current class receives a new current-DF negative projection in the
original feature order. Split/rejoin does not merge candidate identities,
alias resolution, count views or proof keys. No interning builder or refs
survive publication, and models retain no query/history bank.

Query arithmetic, association and feature merge branches are unchanged.
Ranking computes every used class before selecting the caller pool, then
compares original candidate indices through row_classes with the unchanged
prefix_sort. Hence candidate order, unstable legacy ties, repeated names,
unknown-name filtering and nonfinite comparison eligibility are preserved.
Score vectors and diagnostic arrays expand every original row position;
scalar score_parts resolves its row's class without scoring unrelated rows,
as before. Nonpositive rank still exits before query preparation. Parallel
workers write disjoint request-local class ranges and existing fork/join
joins started work; no shared query mutation is introduced.

The adapted malformed fixture poisons the authoritative class of the last
unselected hot row and consistently updates all compiled row references.
Its pool contains the cold row1. Both independent per-row scalar and class
ranking paths still raise Subscript while scoring outside that pool. This
retains the external eligibility assertion rather than testing a stale,
non-authoritative diagnostic record. The separate 8193-document fixture
has a distinct integer feature key in every row, so it creates8193 distinct
recipes; with the recorded32 processors it actually crosses the8192-class
branch and exercises both two/four-shard scoring. The8193-row/two-class case
separately retains alias cardinality and tie coverage.

Independently verified exact committed patch bytes; all five SOURCE.json
source/control pins and their retained copies; all five declared borrowed
A runtime/dependency pins; all five CONSUMED.json retained files; and that
the consumed module differs only by removal of its opaque signature.
Counted1105 actual OK lines in nb.log, verified its recorded SHA256 and
primitive exit0. This includes the prior1100 assertions plus five added
checks, with independent count/formula and per-original-row score oracles,
current DF, collision, callback failure/retry and concurrent-request cases.
The declared command uses explicit HOLDIR=A, local modified hhNB first,
GC1/2GiB and timeout300; unchanged MePo is explicitly skipped.

Public signature declarations and scoring metrics are unchanged; the
signature diff documents the new immutable representation. This is a
functional/source review only: neither latency benefit nor TASK18 gate
completion is established. Integration still needs the affected combined
workflow under the final source/runtime identity chosen by the parent.
