# TASK_14 handoff

## Result

Complete; main commit `3de8f6a80`. Astra approved the final source after
R1--R6 and coverage item C1 were resolved. The parent then completed the
mandatory broad build and full HolyHammer harness on unchanged approved
source. See `REVIEW_14.md` and `FIXES_14.md` for the review evidence.

The implementation now has one full captured-context canonical validator for
generator/load, exact round-trippable real compatibility keys, interrupt-safe
counted binary reads, and `hhLearnCache.CacheFailure` carrying the original
ordinary cause plus known metrics. Derived publication failure remains
`Failed`, reports completed conversion/rebuild work, claims no partial written
bytes, and leaves valid immutable canonical strings manifest-selected for a
zero-re-extraction retry.

The binary format, SHA-1 integrity, source-proof merge/order, hash modulus and
algorithm, post-hash collision deduplication, and all learner/ranking constants
are unchanged. New APIs remain declared in signatures with explicit
`Holmakefile` dependencies.

## Validation

- Restored `timeout 240 ../../bin/Holmake selftest.exe`: exit 0.
- Isolated landed focused `selftest.exe`: terminal exit 0; all Task14 checks
  `OK`, including concrete C/D/O/premise/witness rows and actual interrupt.
- Corrected `/tmp/task14-astra-review/selftest.sml` on fresh
  `/tmp/holyhammer-task14-sol.3xya9q`: build and run exit 0; terminal ends
  `ASTRA_BOUNDED_REVIEW_COMPLETE` with corrected values 1 extraction, 3 read
  bytes, 35 conversions, and one rebuild reason.
- Temporary focus guards are absent and all 51 full-harness calls are restored.

Final pedant, diff/whitespace, source/status/process evidence is recorded in
`FIXES_14.md`. Parent final validation is recorded below.

## Frozen source hashes

```text
35f799988b97b9d92de9da340fdbcceb98fe89c2a17de15c0219038ce1ec4285  src/AI/aiLib.sig
94c74a991c29d21113f06ab3e4d3a9b4fb1a6c938b0d02672ce5854406f05cdb  src/AI/machine_learning/mlFeature.sig
f74dfa20d0d86504d5deb9458ebe7c43d6e166c72bd0af279f349c3c1eab458e  src/holyhammer/Holmakefile
9e5ea88a20445f65ad582411607e19b4c8a836da87b1d9805fcefd7eceaf0458  src/holyhammer/hhLearn.sig
dcfc04ff7276659f49e0b97d7a80693ad77b2059439503cb5f5d54d3e79d4198  src/holyhammer/hhLearn.sml
c5b7e49ae2a1b52a0a02e35bfaf385e515103a461d7a2caf630cceba66ba6ff9  src/holyhammer/hhLearnBase.sig
2e6b419fd9bfa8095331627ddccc5fdec8b87f8c1c5fb7bf5a00cb526a446a11  src/holyhammer/hhLearnBase.sml
c953c64858782a044dee1a04e743fe5e2de60bc4b059d46b4116828f3c200a1f  src/holyhammer/hhLearnCache.sig
1ca5b483a7bc5541b24cf97fa1e277339a90329114c44c4ce1f6949ee0ad162f  src/holyhammer/hhLearnCache.sml
a8c9ded88019c6ff59b400d6c2fc1df7dc39efbeed9d7529675a029e4b12624a  src/holyhammer/hhLearnData.sig
4f5550001fdd47d22f257e4a7c603f878d712a8129ecd9800053a83a8fb18e12  src/holyhammer/selftest.sml
```

## Format and interfaces for Task15

`hhLearnCache` stores schema-1 `HOL4HHI1` binary artifacts: explicit
big-endian fixed-width unsigned integers, payload length and SHA-1 integrity,
strict framing/order/reference validation, and a replaceable buffered reader.
The full key covers canonical/schema, extractor/variant, actual hash/modulus,
kernel/raw schema, policy/exact constants, and applicable revision/view and
committed epoch/generation. `CacheFailure {cause, metrics}` retains known work
on ordinary failure; interrupts propagate.

Rows are identity-labelled sparse unit contributions: unique document integer
features; candidate IDs/statements/aliases/ordinal/document/classification;
and distinct observations with complete premises and witness policy inputs.
Canonical strings remain authoritative. Task15 must perform global view
admission, C/D/O deduplication and priors before composition, with V separate.
Incomplete source proofs remain canonical even when absent from O rows.

`hhLearnBase.generate` publishes/resumes derived artifacts alongside canonical
bases and reports `canonical_extractions` plus `integer_metrics`. Generator
and loader share full captured canonical validation. Valid canonical strings
survive derived publication failure and are reused without re-extraction.

## Parent final validation and next task

`bin/build -t --seq=tools/sequences/upto-parallel` exited 0 on 2026-09-08,
09:43:53--09:59:27 UTC. Its full HolyHammer harness reached the final open
runtime inventory assertion, with 1515 OK lines. All eleven frozen source
hashes above remained unchanged; `git diff --check` passed.

Evidence: `/tmp/task14-parent-final-status.json`,
`/tmp/task14-parent-final-broad.log`,
`/tmp/task14-parent-final-holyhammer-selftest.log`, and
`/tmp/task14-approved-source.json`. This later parent validation is separate
from Astra's source approval. Task15 is next; no Task15 implementation was
included in this commit. Linux coverage passed; required macOS integration
coverage remains a Task30 gate, not a claimed local result.
