# Combined 306 source integration review

Status: APPROVED exact combined source for focused 306 validation. All review
findings are closed; no remaining source findings. Native result, full M
producer and performance acceptance remain pending.

Verified SOURCE.json
`00804d651af28bfcc4cea674d600221d57ec5f9fd4bbb57e0ec91abe92eae38d`,
product `b1462b0777541b3736466722a66f2a34507f1123fbdd24299e7c7e73a0d97ef0`,
driver `8656e60eea747630773d5cfc2671e1144532e4dc1a1dbbe8d0ba86033d0ed956`
and fixture `c8c8149685aa69aea9396c231ed02f137f8ab30fdacfbff84cdb0693bad9d468`.
Independently checked all seven manifest source/fixture pins.

The exact approved helper 9b5e5af/c465cd occurs once in the product. The whole
source after that helper, starting at the fixed-chunk store, is byte identical
to A 5b1f8278: required stores, source caches, writer, serializer, parser,
certificates, V1/public paths and capture/signature behavior carry forward.
No corpus, scratch/work/comparison limit or identity projection changed.

Verified the previous 304 selftest body is an exact prefix, followed by the
two exact reviewed scaling assertions. The driver's accounting-hook and
corrected scaling-hook occur exactly once. Its only changes to the existing
five hook cases are the reviewed two 2224-byte capacity constants. Staged step
injection preserves both owner/aggregate debits before the fixture countdown;
no product flag or public API is added.

The focused helper and fixture reviews are recorded in
[HELPER-SOURCE-REVIEW.md](HELPER-SOURCE-REVIEW.md) and
[FIXTURE-SOURCE-REVIEW.md](FIXTURE-SOURCE-REVIEW.md). The earlier live migration
pattern observation was corrected before helper001 froze; the frozen helper
was already correct. Frozen fixture001's two selector errors were corrected
in fixture002 before this combined source. No false failed native result or
post-freeze product correction is claimed.

This closes the combined source seam without repeating previous whole-codec
review or qualification. No native process, build or separate checkpoint was
started by this review. Root-coordinated 306 must pass and be independently
audited before exact integration and final producer003 binding.
