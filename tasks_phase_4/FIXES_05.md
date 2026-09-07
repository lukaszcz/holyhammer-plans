# TASK_05 review fixes

Status: all six REVIEW_05 findings fixed and validated. The checkout remains
on the standard kernel; no branch, worktree, or commit was created.

## R1 — dependency-source witness identity

`hh-source-witness-v1` canonical data now includes `kernel` versus `supplied`.
The regression merges otherwise equal empty-premise witnesses in both orders,
checks deterministic identical encoding, decodes the result, and verifies that
both source kinds survive.

## R2 — source-proof revision activation

A source proof is active only when its document variant applies and the scopes
of all known resolved premises across all retained witnesses apply. Unresolved
raw IDs impose no guessed scope. Whole original evidence sets containing an
excluded source remain in history. Thus a compatible incomplete source remains
available for future resolution, while an incompatible completed version is
retained in history and cannot manufacture a partial observation.

Regressions cover a bool-local owner with a saved list premise, source-only and
source-plus-direct-observation parity, direct filtering, and an incomplete base
followed by incompatible complete delta across merge.

## R3 — strict pure structural decoding

Frame lengths, sequence counts, and bound indices require canonical natural
decimal spelling. Frames consume their exact payload and sequences consume all
fields. Assumption strings must be strictly sorted and unique. Bound indices
must be within binder depth and the encoded bound-variable type must equal the
corresponding binder type. Validation remains pure and uses no live lookup.

Outer-canonical saved-fact JSON regressions replace only statement metadata and
reject a correctly framed `2x` count, a leading-zero frame length, duplicate
assumptions, and an out-of-scope bound variable.

## R4 — saved metadata before lossy combines

One shared occurrence collector covers fact rows, variant/document subjects,
source owners, resolved witness premises, and observation premises. Each set is
validated at construction, all complete base/delta inputs are validated before
activation or combination, and public observation/source construction and
replacement validate their combined occurrences before deduplication. The map
check is linearithmic and avoids pairwise scans.

Regressions reject individually valid but mutually conflicting document-only
sets and observation sets, direct observation merge, and direct source-proof
replacement.

## R5 — captured inventory order

Fact rows now persist and encode a nonnegative `inventory_ordinal`. Exact
fact-and-variant delta precedence replaces the ordinal with the delta value;
ordered alias union and distinct saved names remain intact. The public consumer
comparator orders by ordinal and then stable exact fact/variant identity for
deterministic ties. Per-theory base producers must rebase local ordinals into
the captured theory order during assembly; lexical identity is only a tie
breaker, never the captured DB first-seen policy.

The regression uses two equal-statement saved facts whose lexical order opposes
their captured order, checks the consumer comparator, and round-trips the
ordinal through the codec.

## R6 — indexed document membership

`evidence_set` builds one local red-black set from each document's complete
canonical string and validates source-proof and observation references with
indexed membership. Exact document identity and the existing missing-document
error remain unchanged, while ordinary validation is
O((D + S + O) log D) rather than a repeated scan of all documents.

Separate regressions reject a source proof and a direct observation that each
reference a consistent but absent document. Existing populated evidence and
codec round trips continue to cover accepted present references.

## Validation

- HolyHammer selftest: exit 0;
  `/tmp/holyhammer-phase4-task05-r6-selftest.log`.
- `bin/build -t --seq=tools/sequences/upto-parallel`: exit 0, ending
  `Hol built successfully`;
  `/tmp/holyhammer-phase4-task05-r6-upto-parallel.log`.
- `tools/h4pedant/h4pedant src/holyhammer`: exit 0;
  `/tmp/holyhammer-phase4-task05-r6-h4pedant.log`.
- `git diff --check`: exit 0;
  `/tmp/holyhammer-phase4-task05-r6-diff-check.log`.
