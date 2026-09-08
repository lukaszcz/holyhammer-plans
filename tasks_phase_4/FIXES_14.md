# TASK_14 review fixes

All R1--R6 findings and coverage item C1 from `REVIEW_14.md` are resolved.
No Task15 composition, ranking change, new lock, branch, commit, or PROGRESS
edit was made.

## R1 -- canonical reuse uses the Task10 validator

`hhLearnBase` now builds one private captured validation context containing
the captured rows, dependency index, exact fact lookup, user-definition
classification, and resolver data. Both `generate` and `load` use its same
canonical row/inventory validation. It requires the intended true feature
mode, current statement-consistent saved IDs, current extractor input and
witness, aliases and ordinals, DB/definition/pure-logic classification, and
exact raw/resolved/unresolved dependency evidence. The existing complete
revision closure and manifest-byte binding checks remain at both call sites.

A rejected canonical candidate may lead to live recapture only after no valid
candidate remains. Derived-cache failures propagate outside that scan. A new
canonical artifact is installed and entered in the manifest before its
derived publication, so a derived failure remains `Failed` while the valid
immutable canonical strings remain reusable on retry without re-extraction.

## R2 -- exact real constant key

All learner constants retain their original numerical values. Real fields in
`constants_identity` now use `Real.fmt (StringCvt.GEN (SOME 17))`, inside the
existing framed identity. The regression pins exact default sparse-NB and
ranking constants and proves that unequal `30.0` and
`30.000000000000004` have distinct keys even though `Real.toString` prints
both as `30.0`.

## R3--R5 -- interrupt-safe counted I/O and failure metrics

`hhLearnCache` has one private counted-reader operation shared by `read_with`
and `ensure`. Reader acquisition and ownership transitions are masked;
actual reads restore the caller's attributes; cleanup preserves a primary
failure; and a close failure after a successful read propagates. The counter
records only successfully returned chunks.

Every cache and generator catch layer reraises actual direct or recursively
wrapped `IO.Io` interrupts through `Exn.is_interrupt`. Cache publication is
outside read-rejection handling. `CacheFailure {cause, metrics}` is the new
minimal signature API for ordinary conversion/publication failures. It
retains observed reads, the rebuild reason, and completed string conversions;
`bytes_written` denotes only a completed validated publication and stays zero
when publication fails. `hhLearnBase.generate` preserves those metrics and
the actual canonical extraction count while returning `Failed`.

## R6 -- redundant validation removed

The decoder no longer asserts its fixed private header cursor offset. Payload
size, digest, and exact EOF checks remain. Document and observation row order
now alone establishes their uniqueness. Candidate identity uniqueness stays
independent because ordinal order cannot prove it, and its check sorts once
without a second deduplication pass.

## C1 -- concrete contribution coverage

The cache fixture now constructs a complete source proof with two retained
retry witnesses and a nonempty complete premise set. It compares exact
document, candidate, observation, premise, and witness-reference records,
including the concrete collision-deduplicated integer unit-df row `[0]`.
The same document is referenced by the candidate and observation; complete
premises and all witness policy fields are checked. No priors, assembled
views, or Task15 projection were added.

## Bounded validation

All temporary focus guards were removed and all 51 full-harness call sites
were restored. Commands and terminal results:

```text
timeout 240 ../../bin/Holmake selftest.exe
```

Exit 0 after the restored source; `selftest.sml`, its loader, and
`selftest.exe` have final timestamps in that order.

The landed focused harness used isolated
`HOL4_HAMMER_DIR=/tmp/holyhammer-task14-landed.VyURZG/state` and
`HOL4_SCRATCH=/tmp/holyhammer-task14-landed.VyURZG/scratch`. Its bounded
actual `selftest.exe` run reached terminal exit 0. Every Task14 check was
`OK`, including precise constants, concrete contributions, observed partial
read bytes, actual and wrapped interrupts, publication-failure metrics and
`Failed` status, immutable canonical reuse, and generator/loader current
classification agreement.

The corrected independent reproduction was rebuilt and run on fresh
`/tmp/holyhammer-task14-sol.3xya9q` state:

```text
timeout 180 $HOLDIR/bin/Holmake --no_prereqs selftest.exe
env TASK14_FIX_ROOT=/tmp/holyhammer-task14-sol.3xya9q \
  HOL4_HAMMER_DIR=/tmp/holyhammer-task14-sol.3xya9q/state \
  HOL4_SCRATCH=/tmp/holyhammer-task14-sol.3xya9q/scratch \
  timeout 180 ./selftest.exe
```

Both exit 0. The terminal ends `ASTRA_BOUNDED_REVIEW_COMPLETE` and reports
`class_change_generator_extractions=1`, `malformed_reported_bytes=3`,
`failed_conversions=35`, and `failed_rebuild_reasons=1` with all corrected
assertions `OK`. The old `/tmp/task14-astra-review/run.log` remains defect
evidence only and is not cited as passing evidence.

Final `tools/h4pedant/h4pedant src/holyhammer`, `git diff --check`, changed
source whitespace, frozen-hash, restored-loader timestamp, status, and process
checks all exit 0. The final process scan has zero matching `Holmake`,
`selftest.exe`, `base-process.exe`, `store-process.exe`, or `bin/build`
processes. These were direct terminal checks; no old review log was relabeled.

The fixing agent did not run the broad build. Subsequently Astra approved
all fixes, including independent public-generator cancellation probes, and the
parent completed the mandatory broad build and full HolyHammer harness on
unchanged source (exit 0). Task14 landed as main commit `3de8f6a80`.
`REVIEW_14.md` records these later gates; all findings are resolved.
