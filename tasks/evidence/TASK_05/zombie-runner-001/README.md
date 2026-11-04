# TASK05 incremental continuation after zombie-test correction

This candidate continues the complete incremental integration sequence after
preservation and invalidation of the failed selftest target. Reviewed
selftest-only fixes are integrated at commit
`e2a5969dc2cc4077fc79f92dd3d30e42c75519e4`. HOLDIR remains bound to the
integration worktree. Historical failed receipts are preserved and are not
claimed as passing tests.

The runner verifies the frozen source, generated inventory, preserved logs,
prior failure provenance, clock library, tools, bootstrap and environment
before launch and immediately before spawning. The reviewed resource and
process controls remain unchanged. After independent review:

```sh
/usr/bin/python3 -B .agent-files/tasks/evidence/TASK_05/zombie-runner-001/launch.py \
  --runner-sha256 c7df8f1321ba141488dca8cc4980315d7e885d342f86871e584fae3b33e78087 \
  --authority .agent-files/tasks/evidence/TASK_05/zombie-authority-001.json \
  --authority-sha256 36f2b2f002285b60a9106d1c0ec98c3b3a0311e774bcbe0a60510899c3938996 \
  --stage integration
```

The launcher rejects altered bytes before stage reservation; that rejection
has no stage receipt. Reserved-stage preflight failures are recorded without
launching a child. Output goes to exclusive `zombie-run-001/integration`.
Review its full build, selftest, owner receipts and coverage before acceptance;
no duplicate selftest is planned.
