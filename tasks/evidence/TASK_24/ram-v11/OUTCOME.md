# V11 final outcome: TASK24 cold PASS

The user-authorized unchanged-candidate fresh cohort passed. All 360 physical
processes were semantic-valid: 336 candidate and 24 independent references.
The 14 physical candidate arms cover 20 logical arms using the existing TASK23
sharing proof, with 24 observations per logical arm. All 720 cold decisions,
including all first-goal groups at both boundaries, and all 76 reference
controls passed. No V8 or qualification observations were credited. See
`COLD_REPORT.md`, `cold-report.json`, and `ACCEPTANCE_MAPPING.md`.

The independent raw audit reconstructed all 360 clocks and agreed with all
1,040 candidate and 76 reference decisions; 30,805 paths were hashed. The full
report is PASS, including 320/320 warm inequalities. The separate
`RESULT_REVIEW.md` accepts the cold comparison result and independently
recomputes all decision ratios and thresholds. It states what prior proofs and
audits it relies on. Warm data is available for TASK25, whose completion is
not claimed here.

The final archive is
`artifacts/task31/task24-ram-v11-final-retained.tar.gz`, size 7,827,599,357
bytes, SHA256 `5f29981fa795bd2bddde25003bbcb07186fc34fad625022fe6e5ec5ca6084c00`.
It was fsynced, fully compared four times, extracted and restarted with exit 0,
the identical report, and no new native or validator. The qualification
archive is `artifacts/task31/task24-ram-v11-qualified.tar.gz`, size
2,208,445,381 bytes, SHA256
`8fe9b761acc51a678bdd94841aa333a7b8d3d7eeb5ae17165fc2aa6b77ed0b80`.
See `retained-final-receipt.json`, `archive-receipt.json` and
`ram-release.json`: verified V11 RAM roots were released after readback and
review. The post-snapshot result review, final receipts and this outcome are
durable evidence sidecars. The restored root remains on persistent storage in
`artifacts/task31/task24-v11-final-replay/`.

V8 remains a valid historical cold failure; the bounded diagnosis did not
reproduce its outlier or establish a remedy. The user directed that it be
regarded as intermittent for the one authorized fresh unchanged run. V9's
failed qualification and V10's INVALID collection remain preserved and give
no timing credit. No benchmark thresholds or clocks were relaxed.
