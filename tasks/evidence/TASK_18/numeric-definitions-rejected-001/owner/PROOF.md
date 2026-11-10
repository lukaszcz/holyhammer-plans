# Numeric definition staging

The private V2 issuer already owns a completely checked immutable arena. Each
of its178,123 M nodes previously built graph_field lists (Text/Index wrappers),
only for verified/define_body to destructure them immediately. Seven scoped
receipt constructors borrow scalar names/references and the existing immutable
Oper argument vector. No input-sized lookup, cache, traversal or proof is added.
The largest receipt has five fields plus one header:48 bytes, using the same
8-byte-word representation bound as the existing node accounting.

Every receipt checks its owner identity and target index before consumption.
Only PrecheckedLayout/ScopedPrecheckedLayout accepts numeric dispatch. The
initial and final current fences stay at their old sites. The issuer uses the
old literal Fields path with custom hooks; consumption rechecks observer
identity, so a hook changed by the initial current fence also takes Fields.
RetainCanonical still accepts only the original Fields receipt.

One shared set of constructors implements variable validation, operator depth
and arity checks, constant activation, application typing and abstraction type
construction. The Fields path preserves its original get/map order. Numeric
Oper resolves argument types left-to-right into one retained list, then checks
all depths in the old order. Explicit recursion builds that one list; no basis
List.tabulate allocation assumptions are needed. Native references reject
negative integers before array access; Bound rejects a negative bound index
before looking up its type. Recipe array publication remains after all checks.
Existing expansion/scan/comparison operations, outputs, and scope/logical caps
are unchanged. No validation is moved to a later query.

## Fixed metadata and frontier

The following conservative incremental bound uses24 bytes per separately
allocated closure plus8 bytes per captured lexical value,16 per ref, and no
compiler environment sharing or closure inlining. Static/global functions and
constructors already exist independently; they are not new captured owners.
The table deliberately counts both steady and construction-only items together.

| Increment over old graph/issuer | Bytes |
| --- | ---: |
| make_indexes: index_charge,count |40|
| demand_indexes: indexes,make_indexes |40|
| index holder ref |16|
| get_index: recipes,count (old get retained) |40|
| ty_index/depth_index/tm_index, one captured getter each |96|
| variable: eager,validate_type |40|
| operator: arities,descriptors,eager,type_recipe,validate_type |64|
| constant: eager,validate_constant |40|
| application: typ,tysame |40|
| abstraction: type_recipe,typ |40|
| definition_scope and definition_id, no captures |48|
| definition_fields, no captures |24|
| verified:14 additional captured values beyond old three |112|
| issuer define_numeric: graph,check_current |40|
| optional index pair plus SOME |40|
| simultaneous index-factory result pairs |48|
| arguments closure plus depth fold closure |72|
| maximum live numeric receipt |48|
| **Total** |**888**|

The remaining136 bytes below1024 cover scalar dispatch/tuple call frontiers.
Old per-node result constructors/Some, retained child lists, per-operator
register closure, arithmetic summaries and traversal stacks remain under their
existing node/edge/work bounds; their representation has not grown. The former
atom_key closure is eliminated, but its savings are not used in the bound.

Previously both256-slot wire-interning arrays were eagerly allocated in every
prechecked graph although verified definitions never access them. Their payload
alone is4096 bytes (excluding headers and old index controllers). Prechecked
layouts now keep them absent; their complete pair is constructed only at first
generic define/node demand and published after its construction callee and
interrupt-attribute restoration return. Failure leaves no half-pair or partial
publication. No new scratch debit, quota increase or error/budget bypass occurs.
Thus the actual private V2 path removes at least4096 bytes of old array payload
while adding at most1024 bytes above: it does not rely on spare capacity in the
existing4096 controller allowance. All other old fees are retained.

RetainCanonical keeps eager construction of the same two indexes in the same
order. It is not the V2-metered path: goal_with_live passes native reserve as a
no-op and retains its existing text/work limits. Its extra fixed metadata is
bounded by1024 above; no old V2 controller receipt is claimed for it, and no
limit is relaxed. Generic-demand and duplicate-key regression compares both
layouts, including exact work totals.

Fixtures compare all seven constructors, synthetic abstraction result types,
forward/negative/wrong-sort references, bound scope, foreign arity, owner/layout
capability rejection, exact4096 type-depth boundary, custom hook traces and
interrupt/retry, a hook flipped at the consumption fence, and actual public
snapshot state parity with positive numeric-path observation. Existing codec
and saved-state assertions remain unchanged except retargeting the constant
observer anchor to the same completed validate_constant endpoint after helper
factoring. Production source has no test counters or fault hooks.
