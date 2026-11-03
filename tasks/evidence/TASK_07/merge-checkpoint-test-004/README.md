# Disposable checkpoint test, v2

Command from the main workspace root:

```
PYTHONDONTWRITEBYTECODE=1 python3 .agent-files/tasks/evidence/TASK_07/merge_checkpoint_selftest_v2.py
```

Before/after SHA-256 files cover the program, test and reviewed 17-file
inventory. The fixture covers staged and unstaged reconstruction, binary,
symlink, source preservation, and an injected failure after marker creation
that leaves `FAILED` and removes `VERIFIED`. The inventory check rejects
changed bytes, mode, missing and extra paths, and changed inventory bytes.
This exercises disposable `/tmp` data only. It does not prove behavior under
uncatchable process termination or filesystem errors that prevent cleanup.
