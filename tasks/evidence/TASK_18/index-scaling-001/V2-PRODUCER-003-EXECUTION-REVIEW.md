# Independent producer003 execution review

Status: INVALID_SETUP for codec and performance assessment. The retained
native failure is genuine; no production codec failure is established.

Verified RESULT.json
`9427ff68884abc147c5a8dc94646b78d967b12b54dd71684dc5abb926147d48a`
and POSTRUN
`f00fd4a13db031b5a67e3a2202d1e8d787979419789b0958260552fea7b07d6e`.
The final source is
`a5de500e90b84bcba70517753cb3804567d5b3963db38a713159417df4e92ed7`,
clean A `017d5236d271ca29958e85830dfe99f2bd95a1f8`, reviewed codec b1462b07.

The preaudit checked all 16 final-source files, the exact 24 bound module
preimages and all 12 sig/sml identities against that git revision, and the
reviewed prefix release. Final readback verified the frozen-input seal and
all 116 declared input hashes, including actual runtime and retained binding
files; POSTRUN's readback equals that finite input map. No inventory or native
qualification was repeated.

All three actual started commands match commands.json. Independently checked
native versus final receipts, recorded durations, exits, RSS, all declared
log/resource/receipt hashes, successful output pins and both completed phase
seals.

- build-state: exit 0, 17.410750112 seconds, .done present.
- export-image: exit 0, 1.548406372 seconds, .done present.
- producer: exit 1, 32.609106286 seconds, RSS 4,454,464 KiB, no timeout,
  Interrupt or OOM; no .done or published output receipt.

The actual producer log ends with
`HH18_SCREEN_EXCEPTION Fail "checkpoint save failed: E"` and contains no
CHECKPOINT marker. Its declared HH18_STATE_DIR is materials/states, which is
absent, as are all four E/R/G/M files. The unchanged producer reads that
directory and calls IO.save without creating it. The epoch preparation
omitted the required empty directory; the earlier path-only preparation
review did not catch this setup requirement. Failure occurs on the first E
save before any corpus checkpoint publication, so it does not test the
scaling repair's full M behavior.

The verified role state and executable are retained, as are the exact actual
24 binding and successful build/export receipts. Source and runtime guards
remain unchanged. No retry, source edit, or native process was performed by
this review. A fresh producer-only epoch may reuse those exact verified
outputs after explicitly preparing and checking its fresh output directory;
producer003 must remain immutable. Full producer and performance acceptance
remain pending.
