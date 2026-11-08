# Independent checkpoint-001 review

Status: PASS for the shared V1 validator extraction and its unchanged legacy
regression checkpoint. No blocking findings. This is not V2 acceptance.

Evidence root:
`.agent-files/task18-structured-codec/.agent-files/structured-codec-001/checkpoint-001/`.

Reviewed frozen source SHA256
`3d89aa490446749a2eed07b5ca3f8d45f9324eede819ad9aaff617212557bb0f`
against the finite BASE/A92 source. RESULT.json SHA256:
`607f0f4677b394d36c1a4e65d0eb397f0c518ea6f85f6dbcafb088ebdf02c951`.

## Source scope

The V1 wrapper still lexes goal frames and checks the recipe count before
building the graph. Extracted graph creation introduces no public debit
before that lexer boundary. V1 passes active for both active/eager flags and
a no-op native-reservation callback. Exact atom/recipe interning, node checks,
descriptor arity registration, live constructors/readback and their public
charges retain their original order. The wrapper then runs node definitions,
root scope/boolean validation, hypothesis ordering and canonical reachability
in the same sequence as A92. Per-root scope work and canonical seen arrays
are still local to their original whole-goal pass.

Public Codec.decode through end-of-file is byte identical to BASE/A92.
V2Syntax parser/materializer helpers have no public decoder call site and
create no checked-row or validation certificate. Their compilation does not
establish their resource safety, canonical behavior or admission correctness.
Final certificates, checked-row admission and outer HHDLTA02 remain outside
this approval. Captured-metadata integration is also outside this checkpoint.

## Execution evidence audit

The frozen fixture selftest, authority pair and legacy-goal source are byte
identical to BASE; selftest SHA256 remains
`771e9a5d1535588e59015e8fcb90f880cd9a03ced4a4d71f186027fd6eeca36b`.
The sole fixture-driver adaptation moves the instrumentation declaration
anchor from goal_with_live to new_recipe_graph; assertions are unchanged.
The checkpoint driver separately fixes its input path and preserves the
actual stage before removing its original temporary directory.

Independently checked all 14 STARTED/result file pins, including the actual
Holmake, hol and hol.state inputs, and all 25 retained stage-manifest entries.
All match. The three runtime SHA256 pins are:

- Holmake: `0a29ef93240c1dc01648fe0323993ce261717da9eef5d27eabd020b1b12808f1`
- hol: `ac1fca522070382e62b34df594a7e178082311aa58139dd7c3150d1b38e54685`
- hol.state: `1cef04bb4b3ea3fc991673f5dfdf642e8b65469bfa07d9891083431b09a54e64`

Independently regenerated the fixture-only source/signature transformations
from frozen inputs without native execution; both exactly match the retained
stage. The transformed source SHA256 is
`c5c810076d5591755f080034d9d319d1c09ce90dfd335eb740aa4946a6878e2c`.
Normal .uo metadata identifies the actual temporary hhLearnDelta, authority
and selftest sources; the declared includes use integration runtime A.

native.log contains exactly 195 successful assertion lines. Both the exit
file and resource record report zero; elapsed wall time is 20.88 seconds.
The retained-stage manifest verifies copy/readback before deletion, and the
original `/tmp/hh-delta-codec-test.6jFNLJZ6` is absent. No native process,
build or additional regression run was started for this review. No timing
gain or full integration coverage is claimed.
