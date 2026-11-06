#!/bin/sh
set -eu
root=/home/lukasz/work/HOL/worktrees/holyhammer
runtime="$root/.agent-files/task05-integration-002"
exec bwrap --die-with-parent --unshare-pid --ro-bind / / \
 --bind /tmp/task16-local-weak-current "$runtime" \
 --bind /tmp/task16-local-weak-tmp /tmp --proc /proc \
 --dev-bind /dev/null /dev/null --dev-bind /dev/urandom /dev/urandom \
 --chdir "$runtime" "$runtime/bin/build" --seq=tools/sequences/upto-parallel
