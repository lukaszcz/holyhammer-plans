# TASK06 overlay authority freeze

Read-only freeze returned 0 with empty stdout/stderr under the command below,
from `/home/lukasz/work/HOL/worktrees/holyhammer`. The authority SHA-256 is
`0b37b5cecf9901b74661b7749c57fd1dadc79694dfc13609725c8c48f97d729e`.
No integration child was launched. The four runner source hashes were observed
immediately before and after the freeze in the tool session; they matched.
The freeze itself did not write a separate automated pre/post source receipt.

```sh
env -i PATH=/usr/local/bin:/usr/bin:/bin LC_ALL=C HOME=/home/lukasz \
  /usr/bin/timeout 300 /usr/bin/python3 -B \
  .agent-files/task06-overlay-runner-worktree/developers/task31/task06-overlay-runner/freeze.py \
  --runner-sha256 41b5151f17aba59c69263977ea8f1d5f25f48ed0987cb285c98cdbec0d06a388 \
  --output /home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/tasks/evidence/TASK_06/overlay-freeze-001/AUTHORITY.json
```

For review, the proposed exclusive output directory is
`/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/tasks/evidence/TASK_06/overlay-integration-001`
and scratch is `/tmp/task06-overlay-integration-001`. Both were absent when
checked after freezing and must be checked again by the one-shot runner. The
runner independently rechecks the authority, candidate/lower source, tools,
loader inputs and capacity before a child can start, and audits after it exits.

Proposed command after review and serial-lane allocation:

```sh
/usr/bin/python3 -B /home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task06-overlay-runner-worktree/developers/task31/task06-overlay-runner/launch.py \
  --runner-sha256 41b5151f17aba59c69263977ea8f1d5f25f48ed0987cb285c98cdbec0d06a388 \
  --authority /home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/tasks/evidence/TASK_06/overlay-freeze-001/AUTHORITY.json \
  --authority-sha256 0b37b5cecf9901b74661b7749c57fd1dadc79694dfc13609725c8c48f97d729e \
  --output /home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/tasks/evidence/TASK_06/overlay-integration-001 \
  --scratch /tmp/task06-overlay-integration-001
```
