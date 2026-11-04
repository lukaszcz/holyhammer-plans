#!/bin/bash
set -euo pipefail
W=/tmp/holyhammer-task07-repair
E=/tmp/holyhammer-task07-repair-evidence
exec bwrap --die-with-parent --ro-bind / / --dev /dev --tmpfs /tmp \
  --bind "$W" "$W" --bind "$W" /tmp/holyhammer-task15-count-fix \
  --bind "$W" /tmp/holyhammer-task14 \
  --bind "$W" /tmp/holyhammer-task14-restoration \
  --bind "$W" /tmp/holyhammer-task06-support --bind "$E" "$E" \
  --ro-bind /tmp/holyhammer-task15-gate /tmp/holyhammer-task15-gate \
  --ro-bind /tmp/holyhammer-task15-evidence /tmp/holyhammer-task15-evidence \
  --ro-bind /tmp/holyhammer-task15-count-evidence \
    /tmp/holyhammer-task15-count-evidence \
  --ro-bind /tmp/holyhammer-task10-evidence /tmp/holyhammer-task10-evidence \
  --ro-bind /tmp/holyhammer-task09-parity /tmp/holyhammer-task09-parity \
  --ro-bind /tmp/holyhammer-task09-parity-evidence \
    /tmp/holyhammer-task09-parity-evidence \
  --ro-bind /tmp/holyhammer-task03-reference /tmp/holyhammer-task03-reference \
  --ro-bind /tmp/holyhammer-task04-evidence /tmp/holyhammer-task04-evidence \
  --ro-bind /tmp/holyhammer-task13-evidence /tmp/holyhammer-task13-evidence \
  --bind "$E/scratch" /home/lukasz/.cache/hol4/scratch \
  --setenv HOLDIR /tmp/holyhammer-task06-support --setenv TMPDIR /tmp \
  --setenv HOL4_HAMMER_DIR "$E/state" \
  --chdir "$W/src/holyhammer" \
  /bin/bash --noprofile --norc -c "$1"
