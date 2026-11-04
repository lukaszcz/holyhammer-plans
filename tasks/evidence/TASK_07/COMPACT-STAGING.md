# TASK07 compact nested staging proposal

Paths below are relative to `.agent-files/`. Stage only these task-owned paths;
include regular files in named directories but exclude `__pycache__`, `.pyc`,
and generated executables/objects. Do not stage unrelated nested changes.

- `tasks/handoffs/TASK_07.md`, `tasks/POPULATION_AMENDMENT.md`, and
  `tasks/evidence/TASK_07/{HANDOFF.md,COMPACT-STAGING.md,WORKTREE-CLEANUP-AUDIT-001.md,reference-compatibility-assessment-001.md,cache-fix-full-profile-comparison-001.json}`.
- Under `tasks/evidence/TASK_07/`: `cache-exact-integration-runner-002/`,
  `cache-exact-integration-freeze-003/`, `cache-exact-integration-run-002/`,
  `nonancestor-75fb-runner-001/`, `nonancestor-75fb-runner-tests-002/`,
  `nonancestor-75fb-freeze-001/`, `nonancestor-75fb-run-001/`.
- Under `tasks/evidence/TASK_07/`: `public-final-fixture-proposal-001/`,
  `public-final-runner-proposal-001/`, `public-final-source-tests-002/`,
  `public-final-freeze-002/`, `public-final-launch-001/`,
  `public-final-launch-002/`, `public-final-run-001/`,
  `public-final-retained-sources-001/`, `public-final-cleanup-001/`.
- Under `tasks/evidence/TASK_07/`: `cache-fix-full-profile-tools-001/`,
  `cache-fix-full-profile-tests-018/`, `cache-fix-profile-owner-tests-004/`,
  `cache-fix-full-profile-plans-002/`, `cache-fix-full-profile-plans-002-launch-001/`,
  `cache-fix-profile-owner-reference-002/`, `cache-fix-profile-owner-candidate-002/`,
  `cache-fix-full-profile-launch-reference-002/`, `cache-fix-full-profile-launch-candidate-002/`,
  `cache-fix-full-profile-owner-proposals-002/`,
  `cache-fix-full-profile-compare-proposal-001/`, `cache-fix-full-profile-comparison-launch-001/`.
- Under `tasks/evidence/TASK_07/cache-fix-composite-tools-001/`: the exact
  `profile_consumer_owner.py`, `profile_consumer_inner.py`, `test_profile_consumer.py`,
  `composite_adapter_mount.sh`, `composite_check.py`, `execute_groups.py`,
  `lower_stage_support.py`, `overlay_tree.py`, `postbuild_inspect.py`, and
  `qualification_stage_graph.py`.
- Under `tasks/evidence/TASK_07/`: `cache-fix-loader-authority-001/`,
  `cache-fix-preload-bindings-001/`, `cache-fix-dynamic-map-001/`,
  `cache-fix-reference-entry-002/`, `cache-fix-profile-stage-003/`,
  `cache-fix-module-sources-002/`, `cache-fix-qualifier-source-reference-001/`,
  `cache-fix-qualifier-source-candidate-001/`.
- Under `tasks/evidence/TASK_07/`: `cache-fix-loader-diag-guard-001/`,
  `cache-fix-loader-diag-provider-002/`, `cache-fix-guard-fixture-001/`,
  `cache-fix-provider-preflight-fixture-002/`, `cache-fix-static-closure-tools-003/`,
  `cache-fix-static-closure-tests-004/`, `cache-fix-loader-dynamic-survey-candidate-003/`,
  `cache-fix-loader-dynamic-survey-launch-003/`, `profile-graph-candidate-001/`,
  `profile-current-inputs-001/`, and
  `population-work-current-candidate-001/qualification/{theories.txt,goals.tsv,providers.tsv}`.
- For each of `tasks/evidence/TASK_07/direct-comparison-develop-003/` and
  `tasks/evidence/TASK_07/direct-comparison-candidate-006/`, stage only
  `OUTPUTS.json`, `MATRIX-CHECKS.json`, `IDENTITIES.json`, `matrix.jsonl`,
  `goal-identities.jsonl`, `preload.jsonl`, `bootstrap.json`, and
  `provider-loads.jsonl`; additionally stage candidate `module-loads.jsonl`
  and `direct-rankings.jsonl`.
- Historical context linked by the handoff: `tasks/evidence/TASK_07/`
  `current-population-qualification-001/`, `current-representativeness-review-001/`,
  `current-context-policy-application-001/`, `extractor-witness-compare-001/`,
  `reference-compatibility-comparison-001/`, `fixed-dependency-model-compare-001/`;
  and the individually linked `composite-direct-owner-candidate-002/output.log`,
  `composite-direct-owner-candidate-003/{COMPLETED.json,output.log}`,
  `direct-comparison-candidate-004/MATRIX-CHECKS.json`, and
  `dependency-trace-owner-{develop,candidate}-001/EXIT.json`.

The large raw current-arm audit/score data and reference rows remain untracked
on disk: three 87 MiB audit files, three 37 MiB metrics files, and the 14 MiB
reference rows. Their exact hashes are in the retained matrix/comparison
receipts. Excluding them from this compact commit does not authorize deleting
them or establish that they can be reconstructed byte-for-byte. Their loss
would prevent direct rehash and full raw comparison replay. Earlier bulky
historical outputs and unrelated user data are also not staged. Check actual
consumers, preserved branches, untracked data and a reviewed per-file retention
manifest before any further cleanup.

`STAGING-PATHS.txt` is the exact sorted, newline-delimited path list for review;
no `git add` was run. It excludes existing unrelated historical plan/progress link targets and
other pre-existing changes, including `tasks/handoffs/TASK_08.md`, which TASK08
owns. Those historical targets remain on disk and are not staged here. Archived policy
snapshots preserve original bytes and their original relative links; those links
are not asserted to resolve from their snapshot directories. All direct links in
the current TASK07 handoff, TASK07 evidence handoff and population amendment
resolve and are included. The separately requested feature-witness worktree
removal is recorded in `WORKTREE-CLEANUP-AUDIT-001.md`.
