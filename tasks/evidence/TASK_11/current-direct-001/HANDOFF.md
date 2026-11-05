# TASK11 direct MePo — evidence for review

This records the implementation and retained evidence. Independent review
passed; the implementation landed in main commit `7ce9c76345`. The source starts at main
`0cd5f77d65027ca6a75bd7334958005f8baee982`; exact source hashes are in the
archive's `.task11-validation/ORIGINAL-HASHES.sha256` and the screen pins.

Ordinary MePo uses a compact checked, context-bound view. It preserves the
legacy public selector's parent-before-child theory order, every qualifying DB
binding and ordered namespace binding, including aliases with equal statements.
The separate kNN view keeps its own distinct-goal semantics. MePo/knn/none
mixtures avoid learning setup; learned filters use the existing learning path.
The immutable typed feature/weight index and request-local relevance states
retain the literal arbitrary-fudge scorer as an independent oracle. Context and
namespace mutation remain serialized during selection.

The corrected fixed-profile comparison in `differential-009/` checked all 64
cells both literal versus indexed and direct public MePo versus the old public
MePo reference (log SHA-256
`43c7de1280bd371553a4283867564774016ca4359dea2738541c7f1bce8fd973`). The
narrow `run-012/` fixture checks legacy pool order, selected equal-statement
alias, namespace invalidation, typed instances/ties, bounds and unchanged
results with an irrelevant in-memory learning context. `alias-run-001/` shows
the public MePo export and kernel reconstruction using the selected alias.
The exact previously failing `test_public_mixed_filters` function passes in
`mixed-run-002/`: both exported per-filter lists match the legacy reference,
and the checked proof uses `hhStatureTestTheory.task07_mixed_add1`. The test is
run in a focused selftest harness, not claimed as a rerun of the whole suite.
The current MePo/E fixture in `public-e-002/` also proves T through real E3.2;
that proof needs no selected premise.

The corrected `screen-002/REPORT.json` (SHA-256
`4bc9a14291e139b1244979f2cdf928a1961571a5d58b74535c509ca753b54d9e`)
uses the adopted natural develop-kNN denominator, three fresh processes per
arm interleaved and 20 warm calls per goal. All eight warm median ratios are
0.161–0.445 and p95 ratios 0.236–0.915; charged-first median/p95 ratios are
0.714/0.704 and process-first ratios are 0.812/0.804. All unchanged 1.10
engineering gates pass in the report. Natural per-goal process-median spread
was 2.52–6.15%. Three processes and correlated repeats cannot certify final
p95 or all-state/all-method behavior. Independent audit reproduced all
warm ratios and verified all 507 candidate rankings against the fixed oracle.

Natural/MePo median batch times were 0.701382/0.332033 s; direct HOL wait4 peak
RSS medians were 2,666,784/2,993,192 KiB; median output block operations were
178,256/178,280 and input blocks were zero. Last observed read bytes were zero
and write bytes 91,267,072/91,279,360, respectively. These sampled byte values
are not final totals: candidate-001 stopped sampling on a recorded /proc
PermissionError, and even other streams are periodic samples.

Failure history is retained, including the initial slow unoptimized MePo
profile and the first typed-index screen, which used the wrong deduplicated
MePo population and is invalid. The affected full selftest in
`integration-001/` correctly failed its existing mixed-filter fixture because
that first adapter omitted an equal-statement alias. The corrected exact fixture
passed as above. The first scoped extraction attempt failed to compile due to a
test helper extraction error, retained separately. A previous TASK09 broad
integration passed its inner build/tests but its wrapper failed unmount cleanup;
TASK10 subsequently passed the prescribed build and unchanged library suite.
The TASK11 evidence here claims the focused affected selftest checks, not a
fresh full TASK11 HolyHammer suite.

Raw outputs, original receipts, changed source and relevant descriptors are in
[evidence.tar.gz](evidence.tar.gz), SHA-256
`5762e968bc561e4dffe28ae54a2fb8c6525fc4beb96923f31c37712aecca1dbb`.
See [relocation and runtime limitations](RELOCATION.md) before replaying.
