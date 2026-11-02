#!/bin/bash
set -euo pipefail
set -C
D=/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/tasks/evidence/TASK_24/ram-v11
cd "$D"
step() {
  local name="$1"
  shift
  printf '%s\n' started > "$D/$name.started"
  local code=0
  /usr/bin/time -v -o "$D/$name.time" "$@" > "$D/$name.log" 2>&1 || code=$?
  printf '%s\n' "$code" > "$D/$name.exit"
  if [ "$code" -ne 0 ]; then
    printf 'PREPARATION_FAILED %s exit=%s\n' "$name" "$code"
    exit "$code"
  fi
}
step prepare python3 -B prepare.py
step memory-qualification python3 -B qualify_ram.py
step prequalification-seal python3 -B seal_qualification.py
printf '%s\n' PREPARATION_READY_NO_NATIVE_OR_VALIDATOR
while IFS= read -r request; do
  case "$request" in
    QUALIFY) step qualification-attempt000 python3 -B qualify_runtime.py ;;
    STOP) exit 0 ;;
    *) printf '%s\n' EXPECTED_QUALIFY_OR_STOP ;;
  esac
done
