# TASK_15 review fixes

All R15-1 through R15-8 findings are resolved and approved by Astra.
Main commit: `d54614864`. The parent subsequently passed the required broad
build and full HolyHammer harness; see HANDOFF_15.md for landing evidence.
The fix-agent execution records below describe their bounded focused runs.

- R15-1: integer artifacts now validate document, candidate, alias, ordinal,
  statement, pure-logic, observation, premise, and witness metadata against
  their own canonical source. The established canonical merge alone constructs
  global base/delta alias unions and delta precedence. Cached document features
  still materialize the final model, with one canonical candidate prior.
- R15-2: delta contribution input is the per-record active projection produced
  by `hhLearnData.merge_evidence`, not a whole-bucket compatibility filter.
  Retained mixed-bucket history is unchanged.
- R15-3/R15-6: the shared counted integer probe preserves bytes, reasons,
  close/interrupt behavior, and is used for installation/user/read-only paths.
  Semantic metadata rejection rebuilds the attributed source from canonical
  strings; valid hits do not rehash features. Read-only access probes a valid
  user source cache before converting and never publishes.
- R15-4: `hhPosixFS.atomic_publish` now handles cleanup around the complete
  rename-and-directory-sync sequence. The redundant cache cleanup wrapper was
  removed.
- R15-5: the exact key-derived model metadata is supplied to both miss training
  and hit restoration.
- R15-7: focused coverage now uses active distinct proofs and asserts exact
  N/df/T/S/references, IDF reals, scores/ranking, restricted V, aliases/order,
  reload identity, active/sparse/reference corruption, nonzero retraction and
  reinsertion, per-record mixed-bucket activation, an outside-C owner, complete
  missing-premise rejection before pure-logic projection, read-only user-cache
  reuse, direct filesystem cleanup/interrupt behavior, and nonempty committed
  store prefix/tail/reset generations.

## Pre-rereview focused evidence

From `src/holyhammer`:

```text
timeout 300 ../../bin/Holmake selftest.exe
env HOL4_HAMMER_DIR=/tmp/holyhammer-task15-fixes-final2-state \
  HOL4_SCRATCH=/tmp/holyhammer-task15-fixes-final2-scratch \
  timeout 240 ./selftest.exe
```

The pre-rereview loader exited 0. The actual executable reached 24 Task15
assertions plus the pre-existing grammar assertion; all 25 printed `OK`, and
the log ends
`TASK15_RUN_RC=0`. Logs:

- `/tmp/holyhammer-task15-fixes-focused-build2.log`
- `/tmp/holyhammer-task15-fixes-focused-run2.log`

The temporary focus exit was removed. A final full-harness loader refresh,
without executing the full harness, exited 0:

- `/tmp/holyhammer-task15-fixes-restored-build2.log`

Final static checks both exited 0 with empty diagnostic logs:

```text
tools/h4pedant/h4pedant src/holyhammer
git diff --check
```

- `/tmp/holyhammer-task15-fixes-h4pedant.log`
- `/tmp/holyhammer-task15-fixes-diff-check.log`

Broad/full validation remains reserved for the parent after independent source
approval.

## Final rereview fixes

- R15-7: the active fixture now compares `prior`, `positive`, `absent`,
  `negative`, and `total` with `task15_real_close` for a/b/pure across the
  canonical, composed, assembled-reloaded, and reinstated models. Their
  nonempty-query rankings are also compared exactly.
- R15-8: `build_from_sources` uses `hhLearnCache.add_metrics` after each
  completed source read and for `read_delta`. A later `CacheFailure` receives
  that prefix exactly once with its original cause; raw interrupts remain
  uncaught. The enclosing rebuild similarly prefixes the known assembled
  rejection on a later source, delta, or publication failure. Successful
  diagnostics still report assembled and source metrics separately.
- Three real-artifact regressions compare every metric field and ordered,
  path-labelled rebuild reasons: earlier conversion plus completed
  publication before a later source failure, reuse of that earlier cache hit
  and read before the repeated failure, and delta publication failure after
  successful source hits/reads. The source failures also retain one exact
  positive-byte assembled rejection. All three require the original `EISDIR`
  cause.

Final bounded commands from `src/holyhammer`:

```text
timeout 300 ../../bin/Holmake selftest.exe
env HOL4_HAMMER_DIR=/tmp/holyhammer-task15-finalfix2.fOyH55/state \
  HOL4_SCRATCH=/tmp/holyhammer-task15-finalfix2.fOyH55/scratch \
  timeout 240 ./selftest.exe
```

The focused loader and actual executable exited **0**. The runtime log has
27 Task15 checks plus the grammar check, all **28 OK**, and ends
`TASK15_RUN2_RC=0`. After removing the temporary focused exit, the restored
loader refresh exited **0**. Evidence:

- `/tmp/holyhammer-task15-finalfix-focused-build2.log`
- `/tmp/holyhammer-task15-finalfix2.fOyH55/run.log`
- `/tmp/holyhammer-task15-finalfix-restored-build2.log`

Final `tools/h4pedant/h4pedant src/holyhammer` and `git diff --check` exited
**0**; logs are `/tmp/holyhammer-task15-finalfix2-h4pedant.log` and
`/tmp/holyhammer-task15-finalfix2-diff-check.log`. No broad/full standalone
test was run; that gate remains with the parent after source approval.

Parent landing: main `d54614864`; all review findings resolved, full build
exit 0 and 1,596 full-harness OK lines on unchanged approved source.
