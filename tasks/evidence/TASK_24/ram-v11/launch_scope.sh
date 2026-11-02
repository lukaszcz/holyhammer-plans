#!/bin/bash
# The gate and the final supervisor run in the same 45 GiB scope.
set -euo pipefail
set -C
D=/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/tasks/evidence/TASK_24/ram-v11
cd "$D"
code=0
python3 -B prelaunch_gate.py > prelaunch-capacity.log 2>&1 || code=$?
printf '%s\n' "$code" > prelaunch-capacity.exit
if [[ "$code" -ne 0 ]]; then
  printf '%s\n' PRELAUNCH_CAPACITY_FAILED
  exit "$code"
fi
printf '%s\n' PRELAUNCH_CAPACITY_READY
IFS= read -r request
if [[ "$request" != RUN ]]; then
  printf '%s\n' STOPPED_BEFORE_FINAL
  exit 0
fi
exec bash final_scope.sh
