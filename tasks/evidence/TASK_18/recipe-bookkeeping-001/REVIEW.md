# Independent recipe-bookkeeping review

Disposition: PASS for the scoped repair; no actionable issues found.

Reviewer: independent managed GPT agent, with no implementation authorship.
Reviewed commit `12bcb1913caeb6ca8090136e4b2ceeaca79a39ce` against
`5e89784979` in `.agent-files/task18-recipe-bookkeeping`. Scope is the
three-file patch and its affected callers, validation, and fixture paths.
This is not TASK_18 completion or performance acceptance.

Read the supplied/current root AGENTS guidance, holyhammer guidance, the
worktree root guidance, TASK_18, TASK_INDEX common contract, relevant revised
plan persistence design, TASK_16, and the implementation handoff. No native
test, build, profile, or broad source inventory was run for this review.

## Correctness and completeness

- `recipe_layout` remains private behind the existing opaque module
  signature. The only product construction of `PrecheckedLayout` is in
  `new_v2_certificates` (hhLearnDelta.sml:4205). Its input is the prepared V2
  arena; public owner decoding obtains that preparation after layout,
  control, payload, and source preflight. Legacy decoding selects
  `RetainCanonical NONE` and retains its canonical traversal.
- `references` is consumed only by `canonical_roots`. The omitted array and
  per-definition list/pair/option store do not participate in semantic
  construction, native validation, scope/order checks, or certificates.
  Every shape accepted by `define_body` is covered by the subsequent retained
  reference extraction, so skipping that extraction removes no independent
  malformed-input rejection.
- The scope identity check and index bounds in `verified` are unchanged.
  Recipe/native arrays, type equality, activation, current-context and
  namespace fences, work accounting, and public admission/quota code are
  unchanged by this patch. The patch introduces no refund or smaller fee.
- `canonical_roots` rejects omitted metadata before allocating `seen`,
  charging traversal work, or inspecting a root. It cannot silently certify
  an incomplete canonical traversal. Scoped retained graphs still support
  canonical replay, including the existing typed-reference fixtures.

## Tests and evidence

The added assertion compares retained and omitted layouts before canonical
replay at expansion budgets 0, 1, 2, 4, and 1000. It compares semantic
outcomes, hook traces, index/expansion/scan/byte metrics, wrong-scope rejection,
and context identity/serial. It also checks successful retained canonical
replay and immediate Internal rejection of an invalid omitted-mode root with
unchanged counters and hook count. The existing retained canonical semantic,
error, and interrupt fixtures are preserved. Existing public V2 tests run
through the changed product selection of the layout.

Read back the retained main and child logs and exit files: 403 main OK lines,
two save-child OK lines, two restart-child OK lines, and three zero exits.
Verified the handoff's SOURCE, RESULT, COMMAND, PATCH, PATHMAP, and main-log
SHA-256 pins. The three reviewed files still match their SOURCE.json pins.
This independently checks the retained receipt and source linkage; it does
not claim a new execution or a fresh whole-tree integration build.

The mode is explicit, its ownership requirement is encoded in the datatype,
and the fail-closed branch makes future canonical misuse visible. No
maintainability change is required. Timing/allocation improvement remains
unmeasured; integration and subsequent TASK_18 acceptance remain root-owned.
