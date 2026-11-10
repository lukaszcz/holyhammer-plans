# Independent monotone-MePo review

PASS, no unresolved findings. Reviewed commit 399a2b4154e7cf1c8eb0ab9a9cc4577d39b9baca
against selective base 0b771fb337fa19e74766a223d1dc246d01c8e4d5. The selective
production source equals aa4ba exactly. Three-file diff and retained patch
00c02d4d78dd20c2535d243434e1f92d0c653fa29e5ce023f9fb0bb23b21b83f match.
No source edits, native tests, timing, profiles or qualification were run here.
User's current AGENTS guidance permits valid unchanged dependency evidence;
WT root guidance was read; no deeper WT AGENTS file exists. The existing
focused selftest workflow is appropriate to this private scoring change.

`add_pconst_to_table` only preserves or prepends ptype_eq-new entries.
Membership is existential, hence forward 1 is absorbing and reverse 2 remains
until forward 1 appears. The production rank_with path constructs every next
relevance table solely by add_fact_pconsts; equal bucket lengths therefore
prove unchanged membership there. Generic table_name_changed, literal
mepo_rank_with_fudge and generic rank_with are byte-identical to the baseline.
No nonadditive/public caller acquired the production-only length assumption.

Scores depend on status at primary indices and their shadows, with all
nonstatus inputs fixed for the request. compile derives each shadow index
from the same fact's full ids list, so every changed shadow is also tested by
the primary-index dirty predicate. Cached bonus/profile aliases share those
same inputs. Status changes mark every relevant dependency; unchanged status
preserves its score. Initial relevance is fully initialized before use.

The epoch advances once, before the first new dirty mark. A wrap clears both
mark arrays before epoch 1 is reused, preserving current statuses. No-change
returns constant false and retains the epoch, so prior dirty marks cannot leak;
a subsequent change advances away from them. Threshold-only retries retain
valid memo scores. All mutable state is request-local; an interrupt/failure
unwinds it, and retry starts fresh without publishing partial request state.
No extra callback, context mutation, cross-request cache or public API change.

Actual evidence: frozen-003's eight declared source/runtime pins and every
retained PATHMAP owned-file hash/size match. The unchanged two-process harness
explicitly loads local hhMePo first and uses selftest.sml with GC1/2GiB and
borrowed pinned A runtime. Its strict && chain and primitive exit-003=0 support
both completed processes. Raw log003 contains 58 OK assertions: 54 prior plus 4
new. It reports 271 actual changing epochs, full old-ranking parity and 271
outputs, with per-update dirty/advance consistency. New coverage exercises
0/2/1 transitions, no-change epochs and typed shadows; existing tests cover
threshold retries, byte wrap and more than two counter cycles. Failed 001/002
primitive exits 1 and zero assertions are preserved and excluded from success.
The private injector only observes production updates; legacy scorer unchanged.

No performance gain, combined-source workflow or TASK18 acceptance is claimed.
The full extraction input main selftest is the immutable aa4ba git blob
7130012f5c77f048ab9b19eafe6ebe5b53db36ed615eb0942fb98d55ebd8fd15;
its executed extracted source is retained in fixtures/stage-3/selftest.sml.
No old WT/stage dependency is needed for retained source/patch/log inspection;
borrowed runtime remains pinned rather than copied. Cleanup is a parent action
after integration. Review scope is the exact three-file repair above.
