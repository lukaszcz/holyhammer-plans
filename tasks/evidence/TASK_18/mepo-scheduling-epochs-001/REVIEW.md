# Independent MePo scheduling/score epoch review

PASS; no findings. Reviewed final commit `ca33e4f01b47bba24631cd47ee540d80921feb7d` against exact selective9fe seam `7b844c4e0dd9b178c4f442a03a67f702b735e83e`, the five changed files, applicable AGENTS/task requirements and both closed functional runs. No reviewer native/profiling/cohort execution or source inventory.

Scheduling now advances its own generation and marks every compiled feature under a structurally grown name, regardless of whether its effective status changes. Production relevance tables only add unique entries, so bucket-length change exactly implements the original name-level table change predicate; marking the fact's own feature IDs covers its scheduling and shadow dependencies. rank_with and the generic scorer are byte-identical to the baseline: rejects/hopeless requeueing, cons ordering, purge, ties and thresholds therefore keep their original semantics. Numeric score generation advances once only on the first actual status-byte change in the update; unchanged numeric inputs may safely reuse their scores without suppressing scheduling work.

Each generation now owns exactly one stamp array. Scheduling wrap clears only dirty_stamps; numeric wrap clears only score_stamps. Wrapped epoch one cannot revive stale entries, and a numeric wrap cannot erase live scheduling marks. Both arrays/ref sets remain request-local; no model cache, quota change or cross-request state is introduced. Existing58 assertions remain, with private helper call adaptations for independent wrap ownership; three meaningful new assertions cover independent-array wraps and the delayed typed chain plus tied/repeated requests. All61 actual OK labels match EXIT0. The real delayed case records9 steps/full generic parity/10 results including both delayed aliases; the original271-changing-epoch parity and existing600-step wrap checks still pass. Test hooks remain confined to staged source.

The second run is exactly one untimed public transfer/right_unique_EQ n128 case, primitive EXIT0. Its HHREF inputs exactly match saved007 slot04, including paths,279-theory order, E checkpoint and goal source; the fixture preserves global bool aliases and ReferenceContext, asserts ordinary LearningSkipped, and uses public select/rank/check/resolve. The retained128 TRANSFER_RANK lines independently equal the complete frozen oracle. The explicit runtime command loads the NEW staged hhMePo first, then unchanged staged holyHammer, then the fixture from reviewed prefix003 code-only zero. Generated local descriptors point H to the new staged M; no old candidate image or opaque reload is used. Source and loader receipts support that route.

This corrects all12 positions (including the two membership differences) recorded in the saved007 transfer output under the matching fixed semantic case. It supports the identified scheduling defect and its repair; it does not turn INVALID007 into valid evidence, prove unrelated failures absent, or grant timing/full57 acceptance. New combined-source integration and the required full cohort remain separate gates.

Verified five retained source pins, exact patch, all24 declared retained stage files, frozen8/16 input identities (prefix binaries via their already-reviewed actual output catalog), both primitive commands/exits and actual61/128 outputs. Report no longer depends on WT/tmp bytes; retain them until root-authorized merge/cleanup.

Final pins:

- repair.patch: `8587b4cad409a0dde5fec8505dd6e02fc758aa12effe62596434a151fb48f94d`.
- SOURCE.json: `f263f4ffe06357d942ed05425f3efa0a7d0cad661a70189c144e5e653e298192`.
- RESULT.json: `77ed9cc31d4963862c4f6a29d93bfde2b454d396eed66b91f183d83f13fc4285`.
- run-001.log: `d337d6ba0d8cb275130ba2a04125fe7bd5f0d61f8436f4320bdb01258979e4d2`.
- transfer-001.log: `491adb5767790a470851a9f4cefaac2f114f41a29cac7fb5d273a8c58a80acc0`.
- PATHMAP.json: `4107300a683481bc5de4c4b85aaf4ad59a4ea60db077e80f5f29c381f89d7c28`.
