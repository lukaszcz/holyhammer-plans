#!/bin/sh
set -eu
root=.agent-files/tasks/evidence/TASK_15/focused-mepo-001
sha256sum -c "$root/inputs.sha256" > "$root/input-check-before.log"
for rotation in 0 1 2; do
  python3 -B "$root/screen-009/trial.py" run 0 "$rotation" "candidate-0-$rotation"
done
python3 -B "$root/screen-009/report.py"
sha256sum -c "$root/inputs.sha256" > "$root/input-check-after.log"
