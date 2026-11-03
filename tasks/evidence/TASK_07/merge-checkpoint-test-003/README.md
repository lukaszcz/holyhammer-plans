# Disposable checkpoint test

Command from the main workspace root:

```
PYTHONDONTWRITEBYTECODE=1 python3 .agent-files/tasks/evidence/TASK_07/merge_checkpoint_selftest.py
```

The before/after SHA-256 files bind both scripts to the run; `exit.txt`,
`stdout.log` and `stderr.log` retain its result. The fixture creates and
deletes only a fresh temporary repository and capture under `/tmp`. It covers
an uncommitted merge, staged text/binary/symlink, a further unstaged text
change, reconstruction, source status/index/HEAD/MERGE_HEAD preservation,
and the manifest hash. It does not run on the task07 worktree and is not a
full adversarial or runtime-identity qualification. Test receipts 001 and
002 predate the current script and are preserved.
