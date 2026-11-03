# Disposable checkpoint test, v2

Command from the main workspace root:

```
PYTHONDONTWRITEBYTECODE=1 python3 .agent-files/tasks/evidence/TASK_07/merge_checkpoint_selftest_v2.py
```

Before/after SHA-256 files bind the program, test and reviewed 17-file
inventory. The fixture covers staged and unstaged reconstruction, binary,
symlink, source preservation, prepublication readback and injected failure
after marker creation. The inventory check rejects changed bytes, mode,
missing and extra paths, and changed inventory bytes. Only disposable `/tmp`
data is exercised. Uncatchable process termination and filesystem errors
that prevent marker cleanup are not proved safe.
