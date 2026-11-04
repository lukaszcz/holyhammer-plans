# Source-bound targeted TASK05 fixture runner

This is a review candidate; no targeted fixture has been run by it. It uses the
reviewed earlier TASK05 owner and capacity guard, with one exclusive output
folder per phase. Source, tools, bootstrap, generated inventory, task-owned
untracked files, fixture state and selected E/Z3 identities are frozen in a
separate phase authority and rechecked before launch. Immutable inputs are
checked after execution. Build/prepare phases may change only their declared
generated/stage outputs, which are captured for review and rebound in a fresh
authority for the next phase. Any owner, marker or identity failure retains a
FAILED receipt and is not retried in place.

The phases are `config-setup`, `unset`, `concurrent-build`, `concurrent-run`,
`fault-prepare`, `fault-build`, and `fault-run`. Config setup runs the original
hermetic test child with the parent's make_fixture layout and typed manifest,
then resets the user config exactly as the parent does. The unset phase checks
that predecessor's receipt and exact fixture, and requires both explicit
unset-HOLDIR assertions. Concurrent run binds the preceding build and generated
executable. Fault build and run bind their respective predecessor receipts,
stage objects and generated inventories; fault run requires six per-mode
success receipts and uniquely successful named assertion lines.

For each phase independently review the exact runner SHA and freeze a fresh
exclusive candidate authority:

```sh
/usr/bin/python3 -B .agent-files/tasks/evidence/TASK_05/targeted-runner-001/freeze.py \
  --phase PHASE --runner-sha256 REVIEWED_RUNNER_SHA --output AUTHORITY_PATH
```

After independent review and pinning that authority hash, launch only that
phase with `launch.py --phase PHASE --runner-sha256 REVIEWED_RUNNER_SHA
--authority AUTHORITY_PATH --authority-sha256 REVIEWED_AUTHORITY_SHA`. The
launcher rejects changed runner bytes before phase reservation, so such a
rejection has no phase receipt. Phase output appears under
`targeted-run-001/PHASE`. The tracked concurrent controller deletes its raw
nine test files after live validation; retained logs and markers are the
available evidence. The instrumented fault fixture tests a derivative and
cannot establish uninstrumented interruption at a chosen instruction.
