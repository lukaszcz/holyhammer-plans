# TASK05 source-bound build owner

This is a proposed configure/integration controller for the fixed worktree and
resource envelope in `../current-integration-plan-001/PLAN.md`. It has not
run either stage. The exact runner, launcher, authority creator, owner and
focused tests require independent review before use. No benchmark is run.

`launch.py` reads and verifies the supplied SHA256 of `runner.py`, then
compiles those exact bytes rather than importing cached bytecode. `freeze.py`
creates an exclusive candidate authority containing the source commit/tree,
runner/launcher/owner hashes, effective environment and compiler, interpreter,
linker, loader and other recorded tool identities. Independently inspect and
pin that authority before invoking either stage. The tool dependency inventory
uses `ldd` on recorded binaries; it is not a complete syscall trace of every
file a tool may consume.

Example only, from the main checkout, after the runner and authority are
reviewed. Substitute independently checked full hashes, and use new paths:

```sh
TASK05_RUNNER_SHA=<reviewed-runner-sha256>
TASK05_AUTH=.agent-files/tasks/evidence/TASK_05/current-build-authority-001.json
/usr/bin/python3 -B .agent-files/tasks/evidence/TASK_05/current-build-runner-001/freeze.py \
  --runner-sha256 "$TASK05_RUNNER_SHA" --output "$TASK05_AUTH"
sha256sum "$TASK05_AUTH"
# Independently review and record that hash before the first stage.
TASK05_AUTH_SHA=<reviewed-authority-sha256>
/usr/bin/python3 -B .agent-files/tasks/evidence/TASK_05/current-build-runner-001/launch.py \
  --runner-sha256 "$TASK05_RUNNER_SHA" --authority "$TASK05_AUTH" \
  --authority-sha256 "$TASK05_AUTH_SHA" --stage configure
# Inspect and independently pin configure/COMPLETED.json before continuing.
TASK05_CONFIG_SHA=<reviewed-configure-completed-sha256>
/usr/bin/python3 -B .agent-files/tasks/evidence/TASK_05/current-build-runner-001/launch.py \
  --runner-sha256 "$TASK05_RUNNER_SHA" --authority "$TASK05_AUTH" \
  --authority-sha256 "$TASK05_AUTH_SHA" --stage integration \
  --configure-completed-sha256 "$TASK05_CONFIG_SHA"
```

Both stages reserve fixed directories exclusively under
`../current-build-run-001` and write `STARTED.json` before fallible stage
preflight; preflight failures write `FAILED.json` without launching a child.
Failures are retained and never overwritten. The launcher rejects changed
runner bytes before stage reservation; that rejection produces no stage
receipt and launches no child. Invalid arguments or an unsafe or unavailable
destination also cannot produce a stage receipt. The integration stage
rechecks the sealed configure receipt set,
full generated inventory and bootstrap identities immediately before launch.
`PREFLIGHT.json` and `RECHECK.json` retain the corresponding observations.
Each stage records the
command, cwd, effective environment, resource observations and process-owner
receipts, verifies all tracked source blobs, and retains generated-file
inventories. Output limits and resources are sampled and may overshoot;
process groups or kernel tasks that escape observation are not certified.
`COMPLETED.json` means these infrastructure checks passed. The actual build
log and HolyHammer `selftest.log`, its coverage and skips, and generated
changes still require independent acceptance review.

The source-only tests do not execute configure or build. Independently review
and supply all three source hashes; the entry compiles those verified bytes
without importing cached bytecode and writes an exclusive receipt directory:

```sh
TASK05_RUNNER_SHA=<reviewed-runner-sha256>
TASK05_TEST_SHA=<reviewed-tests-sha256>
TASK05_ENTRY_SHA=<reviewed-test-entry-sha256>
/usr/bin/python3 -B .agent-files/tasks/evidence/TASK_05/current-build-runner-001/test_entry.py \
  --runner-sha256 "$TASK05_RUNNER_SHA" --test-sha256 "$TASK05_TEST_SHA" \
  --entry-sha256 "$TASK05_ENTRY_SHA" \
  --output .agent-files/tasks/evidence/TASK_05/current-build-runner-tests-NEW
```
