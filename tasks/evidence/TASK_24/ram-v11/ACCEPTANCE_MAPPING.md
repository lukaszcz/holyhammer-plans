# TASK24 V11 acceptance mapping

This mapping records measured evidence; see `RESULT_REVIEW.md` for the separate
review and `OUTCOME.md` for the final closure status.

| Requirement | Evidence |
| --- | --- |
| Qualified unchanged source, runtime and inputs | `qualification-result.json`, `archive-receipt.json`, `INDEPENDENT_REVIEW.md`, `freeze-seal.json` and `delivery-seal.json`; TASK23 frozen source and sharing proof remain applicable. |
| Required observations and sharing | `cold-report.json`: 360 valid rows, 24 references and 336 candidate; 14 physical/20 logical candidate arms, 24 observations per logical arm. |
| Exact results, restore, counters and raw outputs | `final-audit.json` binds 360 raw reconstructed rows, output hashes, validator results, clocks, snapshots and frozen workflow. Raw outputs are in the retained archive. |
| Cold median/p95 and first-goal gates at both boundaries | `cold-report.json` and `COLD_REPORT.md`: 720/720 pass, including every first-goal group; no failures. |
| Reference controls and cohort validity | `cold-report.json`, `final-audit.json`: 76/76 pass; supervisor, run and monitor exit 0. |
| Natural/matched populations and cache conditions | `cold-report.json`, TASK23 source proof: identical audited ordinary corpus, order, features and dependencies. Fresh processes; native ordinary files in RAM; outside bootstrap caches unknown. |
| Preserve history without sample transfer | V8 remains a valid failure, `../ram-v8/OUTCOME.md`; V9 qualification failure and V10 invalid collection retained. V11 uses its own fresh observations only. |
| Independent arithmetic and terminal audit | `final-audit.json`: agrees with 1040 candidate and 76 reference decisions; 30,805 paths hashed; no native or validator launched by audit. |
| Durable complete archive and documented restart | `retained-final-receipt.json`: fsynced archive, four full comparisons, restored `run.py run` exit 0 and identical report, no new native/validator. |
| Warm data carried forward without TASK25 completion claim | `final-audit.json` includes the complete warm report and 320/320 warm inequalities; TASK25 still requires its own acceptance review. |

The audit binds the existing semantic oracle and sharing proof; it does not
independently re-prove them or claim external signatures, off-host custody or
host isolation. See the audit's explicit limitations.
