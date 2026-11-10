# Final independent uniform-count review

Reviewed correction `b46d53b20b9290613f2895682136983b1f8f55ad` over the original
implementation `e80a47234a34ad1aa6a399f59d6f383152d450d6`. The complete patch
is based on `a4db80ca3e`. This follows the preliminary review retained at
`../uniform-count-001/REVIEW.md`.

**F1 is closed. No remaining valid finding or required correction.**
No product edit or native test rerun was made during this review.

The original source review found no product correctness defect. The exact
product SHA256 remains
`bb004dd4427309fdead4c9cb1f81569a9ccad653d75c84ed7a6603c5611b72b2`, and the
correction commit has no product-source diff. Only the existing fixture
signature/private fixture and three selftest assertions change.

## F1 correction

The fixed fixture uses a real V2 meter and one bounded sequence. Three equal
updates of `[1,3,5,7]` assert an actual NumericUniform counter. The next empty
update asserts a NumericTree containing the old frequencies at three each;
this checks use of the previous total even though the outer total includes
the empty update. A genuinely new feature `[9]` asserts actual width-two
NumericBuckets, and `[11,13,15,17]` asserts subsequent wider growth. A separate
plain integer dictionary fold provides the expected exact frequencies. No DF
counter exists in this fixture and therefore cannot satisfy its ownership
assertions.

Scratch equals the actual authoritative frequency-counter charge after
growth. Closing changes the counter to NumericClosed and returns scratch to
zero. With the full scratch allowance externally reserved, the same sequence
asserts NumericFixed fallback, exact values and zero bucket charge; closing
preserves the external reservation, and releasing it returns scratch to zero.
These assertions cover the previously missing seeded-growth and denial paths
without adding a workload matrix.

Failure cases first establish seeded buckets and their exact charge, then
exercise one fixed next feature at both the work hook and replacement probe.
Resource, synchronous Interrupt and queued Interrupt are each exercised.
Work failure preserves the old frequency cells; replacement failure preserves
the newly inserted cell and the old bucket authority, matching the product's
commit order. The independent dictionary oracle checks those exact states.
Each case verifies unchanged old charge, exact close/refund and a fresh
successful metered retry. Existing protected replacement cleanup is thereby
exercised with authority originating in a seeded uniform row.

The generated fixture signature now exports both new test entry points with
matching types. The product signature/public API is unchanged. The three new
selftest calls actually reach these exported checks, as confirmed by their
completed log lines.

## Final receipt audit

- SOURCE.json hash is
  `b6da890dadc5cf60508abbb50a9572e9e19d399be83defd1cfcd51a302e76fe6`, matching
  RESULT. All three current source/harness hashes and all three consumed
  runtime-file hashes match SOURCE exactly.
- COMPLETE.patch and CHANGE.patch match their RESULT SHA256 values and are
  byte-exact git diffs for the full seam and focused correction respectively.
- codec.log matches RESULT SHA256
  `57e8f335790aa76fbed2276598d106c92e323388ffe04408d4e9cb7fe1b6bb73`.
  It contains exactly 430 lines ending in OK, including all seven uniform
  checks and the three new metered checks. `exit` is 0.
- The strict run.sh chain runs provider save/restart before the main selftest
  and exits on either nonzero child result. Thus its completed 430-check run
  supports successful child execution. Individual successful child logs were
  removed by the declared temporary-stage cleanup and are not independently
  retained; RESULT and F1.md state this limitation accurately.
- h4pedant.log records exit=0. A read-only full-patch git diff whitespace check
  also passed in this review. The count worktree is clean at the correction
  commit.
- The earlier uniform-count-002 missing-export static failure is preserved,
  explicitly identified as pre-runtime, and is not counted as passing
  evidence. The original 001 review/evidence remains available.

This closes the requested functional/source review and F1 validation gap for
the pinned count candidate. It establishes no performance improvement,
TASK_18 latency acceptance, or new integration/kernel-library build result.
