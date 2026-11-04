# TASK05 continuation using tested E and Z3 frontend

The failed selftest logs are preserved and its target invalidated. Reviewed Z3
handling is integrated at commit `4b9cf195526587969615c928339a305b7eb2cb78`.
The environment explicitly selects local E 3.2.5-ho and Z3 TPTP frontend
4.11.2; their smoke diagnostics are retained. The owner verifies both native
identities and ldd-resolved dependency graphs before and after, rejects user or
system configuration that could override them, and rechecks the frozen source,
bootstrap, generated inventory and previous receipts before launch. ldd does
not establish a complete dynamic syscall trace.

After independent review:

```sh
/usr/bin/python3 -B .agent-files/tasks/evidence/TASK_05/z3-runner-001/launch.py \
  --runner-sha256 4f65de4e99e508dd8ad42601b4d6ead43527426a160bb608d12b59098186b958 \
  --authority .agent-files/tasks/evidence/TASK_05/z3-authority-001.json \
  --authority-sha256 22672bd854c49f813d45501940e52b5d03ff0f493cc49dffb42d5039ae8ea4e7 \
  --stage integration
```

The exclusive receipt directory is `z3-run-001/integration`. Launcher
rejection of altered runner bytes occurs before stage reservation. Review the
full build, selftest including unset-HOLDIR child, owner receipts and coverage;
no duplicate selftest is planned.
