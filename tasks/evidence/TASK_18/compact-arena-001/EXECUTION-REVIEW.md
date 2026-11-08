# Independent corrected 312 execution review

Status: APPROVED bounded functional execution, no findings. Actual retained-M
decoding, full producer and performance/TASK_18 acceptance remain pending.

Verified native003 RESULT.json
`9ac8e58ce76e0bebdde511fe1724968d826a137d6de92040e6ec98fbaae605fb`
against approved source003
`f0f36d1a44a8f20e9c387e0840f03f65d596649631097ab1b4e7d86a482bdc19`,
product36983be5, driverb1270763 and fixturea38005a9. All seven consumed
source/fixture pins match the source manifest. All 13 before/after source,
driver and actual A runtime pins match INPUTS and independent readback.

STARTED records the actual fixture command from /tmp with A HOLDIR, 180-second
timeout and the fixture's 4096-MiB heap limit. Driver changes from frozen
run.sh are only its fixed source location and stage-retention cleanup trap.
Independently regenerated the finite Python text transformation plus complete
appended SML/signature fixtures; both exactly match the actual retained stage.
Transformed product SHA is
`3a9fbad82872e1f503b40b57fadfe33846b0fc91daf9af8164cb46012b960fd2`;
transformed signature SHA is
`86ae22350b91b98c1840ae6ee16be7c739ed0b8a8c9810975b67bdf8727b3de6`.

The actual log has exactly 312 successful labels, with all prior306 ordered
labels exactly matching the retained index-scaling native001 log. Its six new
labels are the reviewed term-view, scalar-cache, forced-symbol-eviction and
three raw-reference checks. The actual compiled fixture contains source003's
portable predicate, immediate absent-cache/zero-charge guard, dedicated
forced-event counter and consumed-trigger requirement. Its successful
assertion therefore establishes the corrected forced path, not normal-close
counting. The original306 body and six assertion bodies remain unchanged.

Independently verified all 25 retained stage entries against their lengths
and hashes, exact stage manifest
`0b075d2c27809265ce01945feaa8f04705f828194580f02b2324f3b7fd514b02`,
all three ordinary .uo metadata pins and their actual original-stage paths.
The owned original /tmp stage is absent. Resource receipt records exit0,
37.03 seconds elapsed and 3,366,880 KiB maximum RSS, completing within timeout.

Historical native001's exit0 retains the weaker fixture coverage; native002
retains its genuine unsupported-predicate compiler failure and zero
assertions. Neither is relabeled as corrected acceptance. Native003 is the
passing corrected result. Source findings and fixes are recorded in
[FULL-SOURCE-REVIEW.md](FULL-SOURCE-REVIEW.md).

No native run, build, corpus regeneration or inventory was performed by this
review. This closes focused functional validation for exact integration and
the next separately reviewed trial using retained005 M wire. It establishes
neither full M scratch fit nor restore/performance acceptance.
