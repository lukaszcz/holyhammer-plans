# Independent normal023 integration review

PASS for the closed integration milestone; no findings. Learning-heap, original documented REPL, overall normal023 closure and performance acceptance are outside this verdict.

The actual primitive EXIT0, result/done linkage, command/log/resource/source/grant pins, all28 declared SOURCE files,13 explicit reuse receipts and10 retained target snapshots match. SOURCE revision is `9fe827a7bbf097bae3e86d7bbd0d9c4c458334c2`. The declared command is `bin/build -t --seq=tools/sequences/upto-parallel`, from A, with a3600s functional bound; elapsed122.421865644s. The raw log reaches `Hol built successfully.` The phase rebuilt the missing affected targets; it did not rerun every already-current target, as permitted by AGENTS evidence reuse.

Result SHA256 `bace8dc147da65783490dcc9b573fb734985dc94f1997f1cc30f4c0db7e75827`; SOURCE `b378a82d4c3d08bbaa6963cfc3b768a524b6d9db50cf6d37eb3b7d598bc5f302`; INTEGRATION-TARGETS manifest `c37396560ae59be215f90e190b50ac3a4918e0aaa81cf1bd6354c4ed7279f86e`. Both earlier019/021 core-heap maps exactly match the four produced023 heap pins; selected hol.state remains14757766 bytes/SHA256 `e759d0d881151e3fedb90f66a208f76ac9328ea4eb369efe53e4c439ff5a1b5b`.

Observed retained coverage (counts derived from raw successful labels, not assumed totals):

| Component | Observed scope | Execution/reuse |
|---|---|---|
| Postkernel |29 OK labels:13 SHA256 +16 DB binding-ID checks | Applicable passed core target |
| HH main |2178 dotted OK lines;2027 distinct rendered lines; MePo alias oracle/task08/09/final cleanup reviewed separately | Reviewed021 reuse |
| Direct binding fixture |9 checks:3 existing +6 binding-ID cases | Reviewed022 independent reuse |
| Scheduler |6 dotted OK labels | Passed021 reuse |
| NB |1498 `OK `-prefixed checks | Passed021 reuse |
| Observation |52 dotted OK labels | Passed021 reuse |
| Persistence |268 dotted checks +4 signal checks;274 ending-OK lines include target/banner lines | Passed022 reuse |
| Selection namespace |26 named checks +1 success banner | Passed022 reuse |
| Captured setup |51 checks +CAPTURED_SETUP_CHECKS51 | Fresh023 |
| MePo seed |25 checks +MEPO_SEED_CHECKS25 | Fresh023 |
| Delta codec |445 main checks +mandatory4 child checks | Fresh023 |
| Delta integration |43 checks:direct10 +public restart33 | Fresh023 |

Reuse applicability is sound: the exact source delta0d49→9fe827 consists only of the previously reviewed signal-selftest fixture, checked-identity literal-wrap adapter and captured-setup DB-ID fixture. Production modules, main/direct fixtures and core heap identities are unchanged. Retained021 scheduler/NB/observation and022 persistence/namespace hashes match the023 snapshots. The killed021 namespace snapshot is not used as passing evidence; the later passed022 snapshot is used. Earlier aggregate021/022 failures remain failures.

The445 codec raw labels are visible. Its unchanged shell runner must complete save and saved-reload children with EXIT0 before launching the main fixture; each child contains two unconditional provider/compact-owner assertions plus declared state-parent checks. Their successful logs are intentionally suppressed/deleted by that runner, so the four child checks are established by the strict success chain, not invented raw child-label retention.

The delta-integration target uses `(run.sh && run-restart.sh)` with propagated status. The raw log contains direct10, then the write/read/changed authority cases and failed-command/callback-revocation checks. The unchanged restart runner executes five fresh HOL processes serially under `set -eu`, copying the current local authority/learning sources into its owned stage; actual43 labels therefore establish10+33, including the full fresh-process persistence chain. A duplicate standalone public-restart run is unnecessary. All required HOLSELFTESTLEVEL HH targets in the current Holmakefile are covered by fresh023 plus the explicit applicable reused targets above.

No reviewer native execution, new source inventory, runtime copy or consumed-artifact mutation. This report does not claim the later learning-heap/REPL phases are complete.
