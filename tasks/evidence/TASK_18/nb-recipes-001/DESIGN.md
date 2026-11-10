# Exact immutable NB recipe classes

Candidate names, statement IDs, premise aliases, proof keys and per-candidate
count diagnostics retain their original domains and order. Equal complete
integer recipes `(total, ordered feature keys, counts)` share one compiled
record. The key is stronger than equality of floating-point coefficients:
there is no float comparison, tolerance, quantization or NaN identity rule.

The transient bucket builder resizes geometrically. Cached Word hashes
select buckets and reject unequal fingerprints; exact total and full vector
equality decide every sharing hit. Forced all-zero fingerprints are tested.
Its refs, buckets and source lists die before the baseline/model returns.
No interning registry survives in a model or exists globally.

Baseline compilation partitions completed raw rows and compiles each class
once. Attachment completes the original raw-row callbacks/corrections in
existing shards before partitioning. Its temporary seed lookup borrows the
baseline's immutable class records; exact unchanged recipes reuse those
coefficients. Only genuinely new recipes compile logs. Every current class
gets fresh weighted-negative vectors from this model's current DF, including
unchanged baseline coefficients. No old-IDF correction or rounding update
is introduced.

Frozen routing contains a candidate-indexed compiled-pointer vector, an
immutable class vector, and one candidate→class integer vector. The first
preserves existing count/row diagnostic access. Additional routing storage
is O(N+K), approximately one machine word per class and per candidate plus
vector headers, with K≤N. Coefficient and projected vectors are allocated per
class, not per alias. Empty models share baseline routing. Attached models
retain their baseline and current immutable routing only.

Transient interning metadata is O(Kbaseline+Knew+N) references/integers and
borrows row/count vectors; it never copies a vector to construct a key.
Seed and current fingerprints traverse their existing ordered cells, and
exact bucket collisions compare their full vectors. There is no new quota,
D scratch reservation, eviction, history, external data lookup or worker.
This trades setup comparisons/routing for shared coefficient/projection and
score work; no measured speed or peak-memory benefit is claimed.

Each request prepares its query once. Class score workers own disjoint
ranges of a request-local array, and existing fork/join helpers join all
started work. Every USED class is evaluated even if no pool row refers to
it. Rank compares original candidate indices through the class map, then
uses the unchanged exact prefix sort. Public scores and private immutable
vectors expand all original row positions; the diagnostic mutable-array
helper likewise expands. Scalar score_parts evaluates only its requested
row's class, exactly as before. Nonpositive rank avoids query work.

The old scalar-per-original-row arithmetic is retained independently in the
fixture. The private malformed-row fixture now poisons the authoritative
class belonging to the unselected last row, with all candidate pointers
consistent; both old scalar and new rank still raise Subscript. The two
classes in8193aliasrows no longer falsely claim parallel scoring coverage:
a separate8193DISTINCTrecipe fixture exercises both scoring shard branches.

Actual1105 assertions pass once, including the prior1100 semantic fixtures,
sharing/split/rejoin, forced collisions, currentDF, supplied-producer failure
and retry. Signatures add no API. The NB-only runner flag skips unchanged
MePo; its default combined workflow remains unchanged.
