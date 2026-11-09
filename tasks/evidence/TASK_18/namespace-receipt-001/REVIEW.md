# Independent checked-namespace review

PASS for the scoped repair. No actionable issue or open finding.

Reviewed commit `8e5ed242b51f8d8695cd5c8d2cc33d89b964ef3b` against its
parent `e8105742c32a6288a08779f564241c629fb7f065`. Seven changed files;
the earlier staged selector/fixture seams are baseline, not this repair.
Reviewer is a separate managed GPT agent with no implementation authorship.
Read applicable root/holyhammer guidance, TASK_18, TASK_INDEX, relevant plan
persistence design, and TASK_08 freshness requirements. No subordinate AI
AGENTS.md was present in MAIN or the isolated worktree.

## Classification invariant

The cache key compares every ordered value name and opaque compiler value
identity, ignoring only the existing `it` exception. It caches only names
classified as theorem values. It does not cache compiler-resolved theorems.

Inspected the official Poly/ML v5.9.2 implementation, matching the version
embedded in the actual retained A/bin/hol executable. Retained downloaded
files and URL/SHA-256 pins in `primary-polyml-5.9.2/SOURCE.json`.

- [INITIALISE_.ML](primary-polyml-5.9.2/INITIALISE_.ML), lines 1876-1911:
  `printType` delegates to the type printer with an environment whose type
  and structure lookups always return NONE when its namespace argument is
  NONE. It cannot consult current global type or structure aliases.
- [TYPE_TREE.ML](primary-polyml-5.9.2/TYPE_TREE.ML), lines 883-1211:
  printing uses the supplied environment, type-constructor metadata, and a
  fresh local type-variable naming sequence. No global fixity or namespace
  lookup is introduced. Lines 2919-2955 finalize top-level free variables as
  unique monotypes; polymorphic instantiation uses copied type variables
  rather than specializing the global binding's type scheme.

Thus the actual classifier path, Values.printType(typeof value,0,NONE),
depends on that binding's compiler type metadata rather than subsequent
namespace aliases, structures, or fixity. No supported API path was found
that changes this classification while preserving the same global value
metadata identity. This is a principled implementation invariant for the
reviewed runtime, corroborated by direct alias/fixity regression checks.

## Fences, lifetime, and callers

Every checked capture takes fresh before/after allVal enumerations and runs
the original bulk/fallback compiler resolution. A changed value fence fails
before publication. The unsafe generic helper is unchanged, preserving its
TacticToe behavior. The new receipt constructor and cache remain private.

There is one replaceable current classification, with no history chain or
theorem-result cache. Lock-protected publication installs one complete
values/names pair. Overlapping publication may leave an older pair current,
but a later call must compare it with its own fresh enumeration before reuse;
this cannot authorize a mismatched classification. The repair does not claim
new concurrent compiler-execution support for the existing global compiler
scratch references.

Existing context and captured theorem-identity checks remain around the four
public operations: select_current, selection_rankings, selection_check, and
selection_resolve. Moving the shared final value fence into the helper is
safe: the following mepo_against closure performs only context snapshots and
pure theorem-pointer comparisons, with no compiler or namespace effects.
The final context check remains after it.

## Validation evidence and maintainability

Verified all seven changed source pins and the three unchanged staged
dependencies against the frozen manifest. Read the final actual retained
log: 15 public assertions, 11 instrumented assertions, and the AI namespace
oracle completion marker. Stable instrumentation records eight captures,
zero classifications, eight materializations, and sixteen live enumerations.
The final log SHA-256 is
`657226db8fbf1f62f19d701a42ea63759c56c6100ff79a2e02a98eea2e3aa72f`.

Coverage includes raw addition/deletion/rebinding and exact restoration,
mutation inside checked capture at all four public operations, failed-capture
nonpublication, generic fallback parity, actual fixity changes, qualified
smlExecute assignment-target changes, and type/structure alias parity. The
initial failed loader run is retained; the final documented workflow loads
the local checked helper before selectors. The reported final workflow exit
is zero. No native test, profile, or build was rerun for this review.

The change is bounded and keeps reuse in the classification owner, with a
small opaque interface and no parallel namespace framework. No further fix
is required. This review makes no latency or whole-TASK_18 acceptance claim.
