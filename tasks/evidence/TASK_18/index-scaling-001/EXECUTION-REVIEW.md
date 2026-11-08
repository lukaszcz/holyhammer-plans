# Independent 306 execution review

Status: APPROVED bounded functional execution. No execution-evidence findings.
Full producer003, performance and TASK_18 acceptance remain pending.

Reviewed immutable native-001 RESULT.json
`4351b32c30e82ed3255ee8d3827a003cdec7a442f7a018c958213a03e6241292`
against approved source manifest
`00804d651af28bfcc4cea674d600221d57ec5f9fd4bbb57e0ec91abe92eae38d`
and product
`b1462b0777541b3736466722a66f2a34507f1123fbdd24299e7c7e73a0d97ef0`.
All seven consumed source/fixture files match that manifest. All 13 declared
source, driver and actual A runtime pins match STARTED and the after-run
receipt on independent readback.

The recorded command runs the fixture driver from /tmp under the actual A
HOLDIR with a 180-second timeout and the fixture's 4096-MiB heap limit. The
driver differs from the frozen run.sh only in its fixed source directory and
stage-retention cleanup trap. Independently regenerated its finite Python
transformation and appended fixture source/signature; both exactly match the
actual retained stage. The transformed product SHA is
`b89ce7089bc25305ae6c2a3915aaaddc866e347fd6d681359a7a124a34981e0f`;
the transformed signature SHA is
`41e1df9d1f4ba93f62297e5165c245fb3f50d038dad70b09e1b9ccc26a992c0c`.
No native process was run by this review.

The actual log contains exactly 306 successful assertion labels. Its first
304 ordered labels match the retained prior native-002 log exactly. Its two
new labels are the reviewed full-hash/exact-collision and growth/bounded
failure/Interrupt-recovery assertions; they match RESULT and the consumed
fixture. The source and fixture coverage remains as approved in
[FULL-SOURCE-REVIEW.md](FULL-SOURCE-REVIEW.md).

Independently read back all 25 stage entries against their lengths and hashes
and the exact stage manifest
`93c99c775f931534aad73c625f71a51bcdce6e23e02fd10da45e7d2b0192abc0`.
All three ordinary .uo load metadata files match their recorded pins and
refer to the actual original stage. That original /tmp stage is absent.
The retained resource receipt records exit 0, 36.45 seconds elapsed and
3,524,228 KiB maximum RSS. The successful completion did not reach the timeout.

This approves the focused compiler/selftest result for exact integration.
It makes no full G/M producer, restore timing or performance claim and does
not replace the separately required producer003 execution review.
