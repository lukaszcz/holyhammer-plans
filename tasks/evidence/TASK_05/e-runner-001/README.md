# TASK05 continuation using tested E

This candidate continues the full incremental integration after preserving and
invalidating the failed selftest target. Source remains at commit
`54db24c3064b418c151745b63c68271176bf7017`. The explicit environment selects
`HOL4_EPROVER_EXECUTABLE=/home/lukasz/.hol4/hammer/provers/e-3.2/arm64-linux/eprover`
(E 3.2.5-ho); its version and successful tiny-problem diagnostic are retained in
`e-smoke-diagnostic-003/`. The untested `/usr/bin/eprover` failure is retained.

Before launch the runner rejects user or system config files which would take
precedence over this override, verifies the executable's type, mode, resolved
path, content and ldd-resolved dependencies, and checks these again after the
build. `ldd` is not a complete dynamic syscall trace. Source, generated
inventory, earlier failure provenance, preserved logs, bootstrap, tools and
environment are bound by the reviewed owner; previous resource and process
controls remain unchanged. The frozen config-absence checks prevent an
unexpected configuration from selecting a different E; they do not guarantee
against transient filesystem mutation between checks.

After independent review:

```sh
/usr/bin/python3 -B .agent-files/tasks/evidence/TASK_05/e-runner-001/launch.py \
  --runner-sha256 f3a2a22c0f9cec69a6dec0e2097e7a19deed8da7e7cfc2427a945a4de169080e \
  --authority .agent-files/tasks/evidence/TASK_05/e-authority-001.json \
  --authority-sha256 a92ecb4481801c71896c068efde46f79f64ec7c8e9936a51a58e499dd9fc848c \
  --stage integration
```

Altered runner bytes are rejected before stage reservation without a stage
receipt. Reserved-stage preflight failures are retained without launching a
child. Output goes to exclusive `e-run-001/integration`. Inspect the full
build, selftest (including the unset-HOLDIR regression), owner receipts and
coverage before acceptance; no duplicate selftest is planned.
