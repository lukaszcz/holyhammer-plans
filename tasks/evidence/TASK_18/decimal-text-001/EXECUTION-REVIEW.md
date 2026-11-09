# Decimal text execution review

APPROVED for the bounded 349-test functionality run; no findings and no performance claim.

Reviewed immutable RESULT `de05306206c6110402a2ec3bc9d18d10401122ce667c67be2e642cfbcb7b7eae` and POSTRUN `c72f2c4bcab038bcc6ed6a420c9653a27818c8ced74705e50d0a3d1129fcde48` under the decimal component native-001 directory. Source is the approved a892124b snapshot/product c6ce6a03.

Actual COMMAND/STARTED/EXIT agree on PID 4, session 57853 and exit 0. The declared current driver ran with the retained normal runtime, 180-second timeout and 4096-MiB heap/one GC thread. Resources report 41.76 seconds and 4,349,248 KiB maximum RSS; no timeout or signal termination.

Independently read back the receipt links, all 17 before/after inputs including runtime3, all ten frozen source files, all 25 retained stage files (677,121 bytes), and six normal module metadata files. The three .uo files name the original stage. Reapplying only the frozen Python source transform, length injector and signature/source append fragments reconstructs the actual staged SML/signature byte-exactly; the driver differs from frozen run.sh only at declared source-location and retention-trap lines. The exact original temporary directory is absent.

Actual log contains exactly 349 ordered OK assertions: the complete independently retained 345 prefix followed by the four approved decimal cases. DECIMAL_TABLE reports 256 entries, 658 payload bytes and 1,025 reachable words via PolyML.objSize; this is not total image/code/init size. No garbage collection or additional qualification was requested. The run neither binds M013 nor establishes its timing or Task18 acceptance. No native/build rerun was performed for this review.
