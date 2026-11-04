# TASK05 HOLDIR continuation

This candidate continues the full incremental integration sequence after
preserving and invalidating the failed selftest target. The reviewed source
fix is integrated at commit `c829302f76a441cc0f6be39025fad4ec53485a2b`.
`HOLDIR` is explicitly set to the task-owned worktree and pinned in the new
authority. The selftest also contains a separate unset-HOLDIR child regression.
The earlier failures and their receipts remain historical evidence.

The owner checks full postfailure inputs, preservation receipts, provenance,
tools, environment, source and bootstrap twice before launch. The previous
resource and process limits remain in force. After independent review, run:

```sh
/usr/bin/python3 -B .agent-files/tasks/evidence/TASK_05/holdir-runner-001/launch.py \
  --runner-sha256 a6458870c8686e6b79350958c80aff13f5e7eea1885ed606eb9bd194936a0ef2 \
  --authority .agent-files/tasks/evidence/TASK_05/holdir-authority-001.json \
  --authority-sha256 d76c8be9bf4b2489b16fe78f0d5de486624483d7cf9182a9c6f7519ed0c82a92 \
  --stage integration
```

The launcher rejects altered runner bytes before stage reservation; that
rejection has no stage receipt. A reserved stage records preflight failure
without launching a child. The exclusive stage is
`holdir-run-001/integration`; never overwrite it. Inspect and independently
review the full build and selftest, including the unset-HOLDIR child, after
completion; no separate duplicate selftest is planned.
