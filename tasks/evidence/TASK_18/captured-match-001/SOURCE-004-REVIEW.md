# Captured matcher source004 delta review

APPROVED. Reuse the prior product, reader, backend and full fixture reviews;
this review closes only the exact public-error expectation and diagnostic
changes. No product behavior or native success is claimed here.

Source004 SOURCE:
`5e982777eb5cad528123062199c51856661130916cfd037d3864debbdc8c229c`.
Correction patch:
`be35c97ce5a7cf042f9e06c5beef736e96851b104166c7e56abe5cca25e1f415`.
All13 source and19 evidence pins match. Only selftest.sml changed; product
`d9590b64...`, runner `444e4e83...` and both staged module files are exact
source003 bytes. Expected372 and the six new labels remain unchanged.

The first evaluated failing subcase is adapter-setup/1/Fail. The hook raises
exact Fail text inside decode_snapshot_v2, whose existing codec_guard maps
Fail why to CodecFailure(Malformed why), while preserving Interrupt. The
corrected fixture requires that exact constructor and message, consistent
with prior v2c_abort_at; raw Fail is no longer incorrectly accepted.

Every existing fired/stopped/adoption/balance/retry predicate remains. The
failure-only reporter returns its original Boolean unchanged, formats the
captured cause plus event/index and scalar statistics, and prints only when
that Boolean is false. Its D.match_stats annotation is exported by the
existing private staged signature. It introduces no decoder callback or
product-side telemetry and does not catch or replace exceptions.

Native003 remains a failed actual run:
RESULT `254a62b1e26d5cbce154209bbde62a0860f3ffc1c9e463e6d42c8881f0129acf`,
POSTRUN `27134662dce35289f740e28d414fde38e224db9e50d4ed2cab2dcc0de42d6557`.
ActualPID3 exited1 after370 passing checks. Receipt hashes and actual log
were read back; all366 prior ordered labels match exactly, followed by the
first four matcher checks. Composite371 fails at its first error predicate;
later subcases and372 have no passing execution evidence from that run.
The retained failure does not establish a product defect. A new authorized
frozen run is still required. No native execution was performed by reviewer.
