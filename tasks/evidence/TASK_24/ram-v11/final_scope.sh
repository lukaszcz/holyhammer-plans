#!/bin/bash
# Launch once in the qualified 45 GiB scope after the readiness gate passes.
set -euo pipefail
set -C
D=/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/tasks/evidence/TASK_24/ram-v11
cd "$D"
python3 -B "$D/launch_final.py" > supervisor.log 2>&1 &
supervisor=$!
printf '%s\n' "$supervisor" > supervisor.pid
ready_pid=''
for ((i = 0; i < 300; i++)); do
  ready_pid=$(cat resume.pid 2>/dev/null || true)
  if [[ "$ready_pid" == "$supervisor" ]]; then
    break
  fi
  if ! kill -0 "$supervisor" 2>/dev/null; then
    wait "$supervisor" || true
    printf '%s\n' SUPERVISOR_EXITED_BEFORE_MONITOR > final-scope-error.txt
    exit 2
  fi
  sleep 0.1
done
if [[ "$ready_pid" != "$supervisor" ]]; then
  printf '%s\n' MONITOR_START_TIMEOUT > final-scope-error.txt
  wait "$supervisor" || true
  exit 2
fi
python3 -B "$D/monitor_live.py" 4000 > monitor.log 2>&1 &
monitor=$!
printf '%s\n' "$monitor" > monitor.pid
first_code=0
finished=''
wait -n -p finished "$supervisor" "$monitor" || first_code=$?
code=0
monitor_code=0
if [[ "$finished" == "$monitor" ]]; then
  monitor_code=$first_code
  if kill -0 "$supervisor" 2>/dev/null && [[ ! -f run.exit ]]; then
    printf '%s\n' MONITOR_EXITED_EARLY > final-scope-error.txt
  fi
  wait "$supervisor" || code=$?
else
  code=$first_code
  wait "$monitor" || monitor_code=$?
fi
printf '%s\n' "$monitor_code" > monitor.exit
if [[ "$monitor_code" -ne 0 ]]; then
  if [[ ! -f final-scope-error.txt ]]; then
    printf '%s\n' MONITOR_FAILED > final-scope-error.txt
  fi
  exit 2
fi
if [[ -f final-scope-error.txt ]]; then
  exit 2
fi
exit "$code"
