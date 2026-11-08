# Minimal candidate-M reuse plan

Verdict: reuse the exact newly exported producer role executable after its
binding/build/export/producer evidence passes. Another heap/export is not
needed for this next candidate-M diagnostic.

Compared only the declared role sources: M008 roles/hhCurrentRoles.sml,
SHA256 `59c0691aa2aa941ac2f51f47f4aa21a6d2d4a58e8bf68df3459acd78bdbd855f`,
and producer001 materials/hhScreenRoles.sml,
SHA256 `f53e2aad22edd28e60ba36c839b58c60bb146727846a91d2ae9286f1743f18d9`.
Their sole byte difference is the first loadPath material-directory string.
The complete corrected candidate body, producer body and Task18ScreenEntry
role dispatch are identical. New normal metadata selects the new material
sources and final A modules. Export occurs before producer execution, so
producer process mutations cannot change the immutable exported image used
by the later fresh candidate process.

The candidate launch needs only these substitutions from M008:

- argv executable becomes producer001/materials/hh-role.exe, pinned from its
  successful export receipt; keep the same heap/GC flags.
- HHREF_CHECKPOINT becomes its fresh V2 materials/states/M.delta, pinned from
  the successful producer receipt.
- Use a fresh declared epoch tag, working directory and row/result paths.
  Keep HH18_SCREEN_ROLE=candidate, mesh/M/rotation 0, n 128, eight fixed goals,
  160 warm calls, all 279 theories, paths/goals input and independent oracle
  plus complete M projection unchanged.

Reuse the corrected M008 verifier/protocol/clock semantics. Its references
must point at the new candidate rows and producer build-state receipt/log:
actual HH18_SCREEN_PRELOAD calls/nanoseconds must come from
producer001/rows/build-state.log, not M008/rows/role-state.log. Require the
same 14 preloaded-call scope and compare against the freshly recorded duration;
do not reuse the old duration. Adapt the fixed epoch identifier consistently
with the launch and keep all event, ranking, complete-state, capture and late
import assertions intact.

Freeze exact executable/M hashes and reuse the final producer source/final 24
binding and completed-prefix receipts as read-only dependencies. Candidate
preparation must verify them rather than rerun build-state, export or producer.
Use only candidate and verification phases, with the existing no-retry,
resource/clock and receipt guards. Full completed verification remains
read-only. No fresh fixture, semantic oracle or qualification is needed for
this source-identical diagnostic route.

This is a preparation plan only. No native run, build, extra qualification or
runtime copy was performed. Actual producer and candidate results still need
their independent bounded execution reviews; a single diagnostic is not final
TASK18 performance acceptance.
