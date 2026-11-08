# Public V2 frontend: independent resource and certificate review

Frozen frontend001 is **not approved for resource safety**: four concrete
resource-accounting groups below need the checked repair epoch. No additional
certificate, scope, ABA, or publication defect was found in this targeted pass.
Root independently confirmed the findings and dispatched the fixes to counts.
The current working product is being repaired; this report does not approve
those mutable bytes or infer a native result from them.

Reviewed manifest:
`structured-codec-001/frontend-001/SOURCE.json`, SHA256
`4d0dc3e4b0549e96411a3a72f6fd8215053bc8a5999cbfb49d84aadf8e4ef856`.
All seven declared input hashes and the source patch were checked at entry.
The retained exact product snapshot is
`frontend-001/source/src/holyhammer/hhLearnDelta.sml`, SHA256
`0d2cb4cd0768e5ed3848bf4045439c5218b09cc93868dd683a8859d15661c9ad`.
Line numbers below refer to that snapshot. The source patch is SHA256
`374e1c1ea69e4df2f7655d2a962022eaf8f2c8e8b3e7f68a999009f82b264d18`.
I read the design, TASK18 contract and root's explicit resource choices.
Older standalone v2 fragments were used only for orientation; the findings
and conclusions bind the actual frozen product snapshot.

## Confirmed findings

1. **Optional feature cache bypasses shared scratch.** At3550 the V2 owner
   creates `new_feature_hash 65536 16777216`. That helper, at1239 onwards,
   maintains its own dictionary and counters without charging the V2 meter.
   Its optional tree/key retention can therefore grow while the shared32MiB
   arena is already near its cap. This is not the required typed-graph
   exception. Disable this optional V2 cache or debit its allocations to the
   same shared meter; preserve the legacy V1 helper behavior.

2. **Two array charges follow allocation.** `origins_seen` at3541 is allocated
   before its `cells` at3542; `certified` at3543 likewise precedes3544. At the
   scratch boundary these arrays are built before the intended rejection.
   Move each reservation ahead of its corresponding `Array.array`.

3. **Untrusted-arity rendering metadata is built before its own charge.**
   `goal_plan`'s `Oper` branch at2381 builds the `Number` wrappers and child
   accumulator/reversed lists with `vector_map`. Only after that work does
   `emit`, at2357, reserve `192 + 96 * length fields`. Large input arity can
   therefore build this variable metadata before the shared remaining-budget
   guard. Precharge the known field/list capacity before constructing it,
   preserving one shared reservation and matching release. This is initial
   size-planning data, not the post-preflight typed graph and not source K.

4. **Outer raw stamps lack a shared initial reservation.** The tuple/list
   accumulator and reversal at4628–4631 scale with `stamp_count` (up to8192)
   and are built before exact logical L is known, with no V2 scratch debit.
   Reserve the bounded tuple/list metadata before construction. Root confirmed
   that this initial outer metadata shares the32MiB ceiling; no exception is
   being broadened.

All were reported promptly during review. Checked repair validation should
exercise rejection before each affected allocation with little shared scratch
remaining, including high arity and owner-preflight-plus-stamp composition.
A bounded counter test alone does not establish these allocation placements.

## Resource conclusions outside those findings

- Physical input and exact V1-equivalent logical snapshot sizes are checked
  independently against `Codec.limit`. Source K is a checked necessary subset
  of the exact owner gather union: binding/document encodings are unique and
  their frame tags disjoint. Controls can equal keys; exact union accounting
  handles those equalities instead of summing categories twice.
- K is claimed before source compatibility keys are materialized. Each used
  goal belongs to a used binding or anonymous document, giving the stated
  unique-goal bound. K does not constrain rebound target strings; their
  captured-identity output/expansion and admission payload limits remain.
- Lengths, source sums and logical sizes use checked `IntInf` arithmetic before
  narrowing. Parsed counts are checked against remaining wire and hard caps
  before their table allocation; incidence products have bounded dimensions.
  The public guard maps arithmetic/allocation overflow to Resource.
- Per-owner Work reconciliation retains the used counter refs. Owners cannot
  borrow each other's proportional allowance; total logical size and shared
  aggregate preflight accounting are reconciled before admission. Depth,
  repeated-edge scope/type work and saturated type summaries remain bounded.
- The fixed-field typed semantic graph is constructed after exact logical and
  payload preflight under the explicitly chosen existing recipe/edge/depth/
  Work/output limits. I did not reclassify it as optional scratch or identify
  a hidden per-root environment-summary cache. Variable optional structures
  remain subject to the shared scratch rule, including the findings above.
- V2 semantic payload uses the shared128MiB counter. Mixed inner01 uses the
  original single decoder and aggregate totals after each owner, before
  `Stored` publication. Requiring a second V1 parser or an earlier V1 semantic
  summary would contradict root's explicit scope; it is not a finding here.

## Certificate and failure conclusions

The issuer closes over the prepared arena and fresh private scope references.
Production's opaque public signature supplies no constructor or proof flag.
Certificate inspection checks the issuing scope, goal/property, captured
context, environment pointer and mutation serial. The outer and local current
checks retain the namespace-generation fence. Live symbol cache hits perform
those checks; absent a usable namespace fence, symbol certificates are not
cached and live validation is repeated. Neutral syntax does not substitute
for kernel symbol validation or a complete saved target-identity comparison.

Binder/scope checks run per goal/root environment rather than reusing a bound
node's validity by ID alone. Source and rebound ID universes remain distinct;
reused target entries require complete canonical text agreement. Hashes only
narrow exact indexes. No untrusted wire flag or hash-only identity shortcut was
found.

I checked the fixture transformation's eight probe insertions. Each occurs
before a real following current/certificate fence, including successful symbol
certificate hits and post-admission checks. Context.restore's monotonic serial
and the fixture's recorded namespace ABA transitions therefore test actual
following checks rather than merely a notification hook.

Parsed arenas, certificates, staged rows and owners remain unpublished locals.
The final outer current check precedes `Stored`. Failure or Interrupt abandons
that result; the existing protected codec guard restores its temporary global
budget/comparison/restore hooks. No partially checked certificate or owner
publication path was found. This is source reasoning, not an executed IRQ/ABA
result for public V2.

## Validation limit

No native test, build, inventory or qualification was run for this review.
The202 helper/encoder checkpoint did not execute the completed public V2
frontend. The public289 regression and repaired-source review remain pending.
The separate full-format/admission reviewer owns its reported positive-fixture
correction; this targeted review does not relax the single-descriptor owner
policy or promote that fixture to a production issue.
