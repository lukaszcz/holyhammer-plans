# Prospective independent audit reuse for actual004

The existing `audit_actual_003.py` supports actual004 unchanged through its
CLI. No new script, patch, framework or qualification is needed. No audit
was run against the pending actual004 outputs during this preparation.

The reviewed source hash remains
`2b0292104d52b0e18725792b591ab591f34458b30192a6bf038e0efe0d718f0c`.
Its first argument supplies the epoch directory; its second supplies a new
exclusive output JSON path. It derives the epoch name from the frozen
manifest and validates every row/start/event against that name. The `003`
in the filename/usage string is not a data-path or epoch restriction.
For normal actual004 completion omit the optional recovery argument.

Read only the prospective actual004 frozen manifest and controller during
this check. They satisfy the audit's existing version/schema constraints:
`task18-postcold-controller-enumtype-v2` and
`task18-postcold-enumtype-v2`. Both frozen and actual controller hashes are
`cc625b23d661a0ccdb031c033f5278d95e45d361d8db8e7ed946eb3bb82fb5db`.
The declared cohort remains 57 slots and eight goals. The fixed 512 latency,
66 reference-validity and 57-row requirements are unchanged; no denominator
or arithmetic adaptation is proposed. The predeclared resource policy is
7200 seconds, 8 GiB maximum RSS, 8 GiB available-memory and free-disk floors.

After the full57 closes and root authorizes the actual audit, run from MAIN:

```sh
python3 -B \
  .agent-files/tasks/evidence/TASK_18/engineering-57-001/audit_actual_003.py \
  .agent-files/artifacts/task31/reference-refresh/epochs/task18-engineering-final-004 \
  .agent-files/tasks/evidence/TASK_18/engineering-57-001/INDEPENDENT-AUDIT-004.json
```

The script still uses Decimal precision 50 and ROUND_HALF_EVEN, recomputes
nearest-rank decisions, accepts only the three declared normalized Decimal
clock-to-string conversions, and preserves FAIL/INVALID outcomes. It imports
no benchmark tools and launches no child. All seal/hash/raw protocol,
deadline, resources and exact-coverage checks remain active. This preparation
does not assess pending timing data or claim an actual004 result.
