# Independent public V2 frontend source review

Status: changes required before the public V2 native checkpoint. One definite
fixture blocker was reported immediately; the separate resource review also
has two findings pending resolution. No additional production semantic defect
was found in this full-flow review. Native public V2 acceptance and performance
acceptance remain outstanding.

Reviewed frozen frontend-001/SOURCE.json SHA256
`4d0dc3e4b0549e96411a3a72f6fd8215053bc8a5999cbfb49d84aadf8e4ef856`,
product SHA256
`0d2cb4cd0768e5ed3848bf4045439c5218b09cc93868dd683a8859d15661c9ad`,
patch SHA256
`374e1c1ea69e4df2f7655d2a962022eaf8f2c8e8b3e7f68a999009f82b264d18`.
All frozen source/patch/design manifest pins were checked independently.

## Findings

1. **Blocking fixture contradiction.** selftest.sml's v2c_cross_schema has
   two descriptors in one owner. v2c_raw_wire wraps exactly that single owner,
   and v2c_cross_loaded calls the public decoder expecting success. Outer V2
   restore correctly retains the existing nonempty/single-descriptor owner
   rule, so this declaration necessarily raises "empty or mixed-descriptor
   owner" before the expected 289 checks complete. Keep the production rule.
   Move within-arena schema-independent binding sharing to a private checked
   arena/materialization fixture, use separate owners for the public positive
   case, and cover a mixed-descriptor owner as a public rejection. Reported
   immediately to root and implementer.

2. **Separate resource-review findings must be closed.** The resource reviewer
   identified an optional feature-hash cache outside the shared scratch meter,
   and origins/certification arrays allocated before their scratch precharge.
   These are owned by that reviewer; this review does not waive them or
   duplicate its budget analysis.

## Canonical and semantic boundary

The physical parser bounds references and requires backward type/term edges.
Checked layout rejects duplicate/unused tables and verifies first-use
postorder. Exact structural keys are injective by induction over unique
children; bindings key compatibility/name/goal, excluding schema, and their
stored descriptor must be the first-use document descriptor. Every later use
must retain that compatibility. Documents retain their full descriptor,
subject variant and exact ordered raw features. Numeric hashes are checked
against those raw values before checked rows are produced.

The materializer restores the existing local first-visit goal numbering and
framed saved/document grammar. It distinguishes type and term IDs. Every
used goal is reached through a used document or binding. The private issuer
builds typed recipes, then each neutral root separately checks boolean sort,
unfolded binder scope/type and canonical hypothesis order; global term sharing
does not discharge a different binder environment. Source and current
descriptor arities are registered separately using exact atom identities.

Anonymous activation validates the reachable types/constants through exact
kernel constructors/readback before issuing a live property. Saved activation
requires equality with the complete captured target identity; unavailable
bindings remain inactive. It retains the established V1 neutral-plus-captured
identity rule rather than treating neutral syntax as live symbol authority.
Certificate reuse checks arena-scope/context/environment/generation and the
available namespace fence; absent namespace evidence disables symbol-proof
reuse and live reuse revalidates. Final publication remains fenced. No wire
flag or production public signature exports a certificate constructor.

## Checked rows, owners and public state

Source document IDs and offset binding IDs remain distinct from exact
canonical rebound IDs. Source-target cache consistency is checked, and exact
rebound interning plus collision tracking prevents two distinct source proofs
silently merging. Effective count premises exclude captured pure bindings;
all dependency identities remain in admission membership and quotas. The
exact approved replay fragment occurs once, preserving retained/active folds,
duplicate/provenance behavior, DF/count staging, immutable freeze and cleanup.

Witnesses authorize each complete descriptor only after schema agreement.
Denied/missing authority keeps neutral retained evidence. Outer restoration
checks each owner, aggregate totals and controls before publication. The
stamped representative is resolved against retained source rows/origin order,
then applied to the authorized projection. Refresh, recontext, updates and
reset preserve both outer version and each existing owner's version; newly
created owners remain V1. Empty outer02 and outer02 with only inner01 owners
retain their envelope version. Default encode_snapshot remains V1.

Unchanged state/count APIs feed the same NB attachment/ranking integration;
the fixture compares exact rows/identities/counts/DF and ranks, rather than
relying only on usage totals. Public V2 execution must still establish those
assertions on the final fixed source.

## Legacy and mixed-format preservation

The V1 owner decoder is byte identical to the previously approved extraction.
The V1 outer decoder matches A92 after removing only its renamed function,
inert format fields and whitespace. Public V2 dispatch is separate. The
approved encoder and replay fragments each occur exactly once; production
signature and legacy 195 fixture prefix are unchanged.

For outer02, all V2 arenas receive layout/length preflight. Shared source K
bounds source compatibility-key allocation before the exact logical-L
reconciliation. Legacy inner01 contributes its physical owner length to K,
then uses the original parser/admission exactly once; aggregate semantic
totals are checked after each restored owner before publication. This does
not promise that every mixed-format semantic overflow is detected before
materialization. Requiring a duplicate V1 summary parser would move the
established compatibility boundary and is not necessary under root's resolved
policy. Rebound target expansion and semantic admission retain their separate
limits. Detailed scratch/work/fence arithmetic belongs to the coordinated
resource review.

No native run, build or broad inventory was performed. Earlier unchanged
component evidence was reused. Fixes require a new frozen source identity,
targeted review of their delta and the first public V2 regression checkpoint.
