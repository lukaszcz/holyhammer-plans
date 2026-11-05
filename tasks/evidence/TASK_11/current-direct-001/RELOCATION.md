# Relocation and runtime limits

`evidence.tar.gz` contains paths relative to the original worktree root
`.agent-files/task11-current`: `.task11-validation/` contains the commands,
plans, PINS, outputs and original owner/consumer receipts; `src/holyhammer/`
contains the exact changed source and documentation. Writable overlay upper,
work, merged and temporary directories are excluded. The failed full
selftest's log is retained as `.task11-validation/invalid-integration-selftest.log`;
selected rebuilt descriptors are in `retained-runtime-descriptors/`.
`ORIGINAL-HASHES.sha256` records important original file hashes. No original
receipt has been edited to change its absolute paths. Its PINS and commands
still refer to the former worktree location; extraction elsewhere requires an
explicit path mapping or restoration at that location. The archive alone is
not a self-contained runtime or automatic replay environment.

The measured common runtime used `.agent-files/task05-integration-002` plus
retained TASK09 layers `.agent-files/tasks/evidence/TASK_09/it-cache-integration-001/upper`
and `warm-combined-integration-run-002/upper`, and these pre-existing layers:

- `/tmp/task07-profile-candidate-overlay-003/upper` (approximately 105 MiB);
- `/tmp/task09-warm-continuation-run-002/upper` (approximately 804 MiB);
- `/tmp/task09-warm-integration-run-002/upper` (approximately 114 MiB).

These runtime layers are not inside this archive. They were present at the
measurement; TASK12 also uses them and they must remain until its work is
finished. Loss of them limits exact runtime replay, even though archived raw
observations and receipts remain inspectable. Source/runtime pins, heap hash,
plans, environment, and exact measured commands are retained in the archive.
