#!/bin/sh
# Focused filesystem and authority tests against a matching HOL runtime.
set -eu
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
source_dir=$(CDPATH= cd -- "$here/.." && pwd)
repo=$(CDPATH= cd -- "$source_dir/../.." && pwd)
HOLDIR=${HOLDIR:-$repo}
export HOLDIR
stage=$(mktemp -d "${TMPDIR:-/tmp}/hh-persistence-selftest.XXXXXXXX")
# A signal may leave a foreground child running; preserve its inputs.
on_signal () {
  trap - 0 HUP INT TERM
  printf 'Interrupted; retained test stage: %s\n' "$stage" >&2
  exit "$1"
}
trap 'rm -rf "$stage"' 0
trap 'on_signal 129' HUP
trap 'on_signal 130' INT
trap 'on_signal 143' TERM
# The filesystem suite may drop to an unprivileged UID for permission checks.
chmod 755 "$stage"

run_case () {
  case_name=$1
  heap=$2
  source_file=$3
  case_dir=$stage/$case_name
  mkdir "$case_dir"
  chmod 755 "$case_dir"
  cp "$source_file" "$case_dir/selftest.sml"
  cat > "$case_dir/Holmakefile" <<MAKE
INCLUDES = $HOLDIR/src/holyhammer $HOLDIR/src/AI/machine_learning/reference
MAKE
  case "$case_name" in
    filesystem)
      cp "$source_dir"/hhDeltaIO.sig "$source_dir"/hhDeltaIO.sml \
         "$source_dir"/hhDeltaIOSelftest.sml "$case_dir/"
      cat >> "$case_dir/Holmakefile" <<'MAKE'
hhDeltaIOSelftest.uo: hhDeltaIO.uo
selftest.uo: hhDeltaIOSelftest.uo
MAKE
      ;;
    replay|observer-limit|observer-chunk|coalesced-observer-failure)
      cp "$source_dir"/hhAuthority.sig "$source_dir"/hhAuthority.sml \
         "$source_dir"/hhGlobalObserver.sml "$source_dir"/hhLocalWitness.sml \
         "$case_dir/"
      cat >> "$case_dir/Holmakefile" <<'MAKE'
hhLocalWitness.uo: hhGlobalObserver.uo
hhAuthority.uo: hhLocalWitness.uo hhGlobalObserver.uo
selftest.uo: hhAuthority.uo
MAKE
      ;;
    source-cursor|coalesced-cursor)
      cp "$source_dir/../../tools/parsing/HOLSource.sml" \
         "$case_dir/HOLSource-under-test.sml"
      ;;
  esac
  printf 'Persistence selftest: %s\n' "$case_name"
  (cd "$case_dir" &&
    "$HOLDIR/bin/Holmake" "--holstate=$heap" selftest.uo &&
    HHDELTA_IO_HOL="$HOLDIR/bin/hol" HHDELTA_IO_SELFTEST=selftest \
      "$HOLDIR/bin/hol" --gcthreads=1 run "--holstate=$heap" selftest)
}

run_case filesystem "$HOLDIR/bin/hol.state" "$here/selftest.sml"
run_case authority "$HOLDIR/bin/hol.state0" \
  "$source_dir/authority-selftest.sml"
run_case bootstrap "$HOLDIR/bin/hol.state0" \
  "$source_dir/authority-bootstrap-selftest.sml"
run_case replay "$HOLDIR/bin/hol.state0" \
  "$source_dir/authority-replay-selftest.sml"
run_case observer-limit "$HOLDIR/bin/hol.state0" \
  "$source_dir/observer-limit-selftest.sml"
run_case observer-chunk "$HOLDIR/bin/hol.state0" \
  "$source_dir/observer-chunk-selftest.sml"
run_case quse-bulk "$HOLDIR/bin/hol.state0" \
  "$source_dir/quse-bulk-selftest.sml"
run_case source-cursor "$HOLDIR/bin/hol.state0" \
  "$source_dir/source-cursor-selftest.sml"
run_case quse-passive "$HOLDIR/bin/hol.state0" \
  "$source_dir/quse-passive-selftest.sml"
run_case coalesced-cursor "$HOLDIR/bin/hol.state0" \
  "$source_dir/coalesced-cursor-selftest.sml"
run_case coalesced-observer-failure "$HOLDIR/bin/hol.state0" \
  "$source_dir/coalesced-observer-failure-selftest.sml"
