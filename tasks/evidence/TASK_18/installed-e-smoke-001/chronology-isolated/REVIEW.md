# Independent whole-function review

PASS for the isolated complete `test_hhEval_training_views` fixture only.
This does not certify the remaining default main, full core milestone or
TASK18 performance acceptance.

The staged function is byte-identical to integration `ab48db9b27`, lines
15361–18838: 185012 bytes, SHA256
`6b3fcd5058d5e70e5d61de714e678fc1e03ac29211dfcf954c55245a11b36a91`.
Only the outer primary dispatcher and this one caller differ. The owning
body contains no primary/extended dispatcher, completion-counter or
HHCONFIG_TEST_ROOT references. Its original namespace/output setup and
final idempotent cleanup remain. The wrapper reads metadata without GC,
attempts cleanup on errors and preserves the original exception first.
The transported object descriptor changes only its own module/source paths.

Actual primitive exit is 0, with no timeout, 717.575405 seconds elapsed and
1187984 KiB maximum RSS. Exactly one ENTRY, EXIT and COMPLETE marker appears.
All 62 dotted OK labels between ENTRY and EXIT pass, including the original
worker, crash/restart, bad-certificate and nonempty ancestor-base cases.
There is no ERROR, out-of-store or uncaught-exception marker. The complete
SML source also reaches its final cleanup with process exit0.

Read back all 11 frozen inputs and six retained mappings. The three retained
original source files match their exact ab48 Git blobs. The command directly
invokes the declared new-core heap with a 4096 MiB cap, one GC thread and the
retained official E executable; its runtime options precede `run`. No heap
increase, minimum-heap change, profiler or forced GC occurred. Commit readings
in mode0 are descriptive, not a launch gate. The initial incorrect gate abort
ran no native child and remains preserved. Printed SML statistics are depth
truncated, so no detailed allocation or old-OOS cause is inferred.

One review finding was corrected: the initial metadata counted 61 labels
because a long label ends `...OK` without whitespace. Counting with
`\.\.\.\s*OK\s*$` finds 62. The original metadata is retained under
`before-label-count-fix-001`; raw source, exit and log were not changed and
no native rerun was needed. No findings remain.

Frozen evidence hashes:

- SOURCE.json: `2e821ef5c6a1d83ff18bba5c19285657d351aebb03fbf6fcc7761733a704ce5f`
- EXIT.json: `c06f1638237cf5e9b086c00f3a2bc6d4cca869c1d9d6bef21a2e93e306bcfa1f`
- Corrected RESULT.json: `dce01a8b6568dba49ee10d580408c7d43971463c2fe03b5e941ec6b860e01ce5`
- native.log: `5b691035c74fbb0bd34618e4a5209b4d9c44939434e3ec314071153f757a722a`

The exact function result may be reused by the reviewed mandatory fresh
process split. Its unchanged existing dispatcher and new target graph are
reviewed separately. Actual remaining main coverage and final composition
are still required; neither the failed original core run nor a training log
may be relabeled successful.
