# Document/feature spans — source review candidate

BASE: A9737b3fe3268cf8486df6913c089718166c790f2 targeted eight files,
recorded in BASE.json. This worktree was created from origin/develop. The
BASE-relative source.patch changes hhLearnDelta.sml and codec run.sh/selftest
only. No runtime was copied, modified or executed; no profile was run.

## Product

- codec_compare_ranges factors the existing metered 2048-byte chunk loop.
  Owned comparison retains pointer/cache policy and short String.compare.
- Codec.span_compare uses offset views when unmetered. When metered, it uses
  the same step/miss/prefix debit schedule directly only for differing lengths
  with min length <4096: unequal lengths exclude pointer equality, and the
  existing pair cache cannot apply below4096. Equal-length/long pairs fall
  back to the original owned comparator. No new comparison cache is added.
- Codec.span_hash runs the exact aiLib polynomial/modulo expression over the
  checked range. It neither hashes surrounding owner bytes nor introduces
  charges absent from hash_string.
- document uses span_fields for outer document/features containers. It still
  parses ALL frames before strict ordering, then checks count, computes the
  same unique integer hash set, checks it, and finally validates the subject.
  Raw feature count remains distinct from hash-set cardinality.
- Goal callbacks still receive an owned goal string. Saved subject identity
  comparison/validation remains exact. Goal caches/arity/live checks do not
  change.
- target_saved avoids copying its large statement on compatible candidates,
  retaining the original full identity and all existing binding checks.
- new_documents parses checked views, retaining the original compatible key
  after the same active/saved checks. Changed descriptors/subjects construct
  owned fallback strings as before. No parser/accounting call is skipped.

## Accounting/error proof obligations

scan_frames is unchanged and receives the same payload lengths, in the same
order, so expanded-byte charges and frame error ordering remain. Tags and
atomic descriptor/identity comparisons still call the existing comparator.
Feature ordering stays before the count check and before hashing; hashing
stays before subject parsing. Range comparison preserves exact successful
prefix debit amounts, failed debit attempts and comparison steps. Its direct
metered path excludes every owned pointer/cache shortcut by construction.
Hash recurrence starts at zero and visits the identical ordered byte stream
using the exported hash_modulo and identical integer arithmetic. Distinct
strings with colliding numeric hashes remain distinct raw features.

The span hash/range helpers are internal and consume ranges established by
scan_frames. Native fast paths still inspect at most2048-byte chunks before
charging, with at most one such chunk rescanned to locate a mismatch.

## Differential fixtures

The fixture injects the exact frozen BASE owned document function as an
independent oracle. Nine appended check sites compare full outcome, expanded
byte count, comparison step count, prefix debit trace and exact goal callback
requests. Inputs include arbitrary byte atoms, NUL/non-ASCII, prefixes, empty
and duplicate features, both comparator fallbacks, explicit modulo collisions,
malformed outer/feature/subject frames and count/hash precedence. Expanded,
step/scan resource and interruption boundaries are compared. Public restores
also reject malformed source documents when target bindings are unavailable.
Earlier fixture text is byte-identical. No production signature changed.

STATIC-RECEIPT.json enumerates finite cases and source identities. The only
executed checks were Python fixture transformation assertions, shell syntax
and whitespace checks. transformed-source/ retains the generated review
source, not compiled/native outputs. It is not passing native-test evidence.

Root must arrange independent review and explicitly grant any native lane.
