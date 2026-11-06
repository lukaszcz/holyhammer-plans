#!/bin/sh
# Run only after HOLDIR is fully built and no other timed test owns the lane.
set -eu
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
source_dir=$(CDPATH= cd -- "$here/.." && pwd)
: "${HOLDIR:?set HOLDIR to the completed, configured HOL runtime}"
: "${HHDELTA_INPUT:?set HHDELTA_INPUT to the frozen TASK10 input directory}"
: "${HHDELTA_PATHS:?set HHDELTA_PATHS to matching runtime load paths}"
: "${HHDELTA_THEORIES:?set HHDELTA_THEORIES to the frozen theory list}"
: "${HH17_HOLSTATE:=$HOLDIR/bin/hol.state}"
: "${HH17_N:=both}"
case "$HH17_N" in 1024|8192|both) ;; *) echo "bad HH17_N" >&2; exit 2;; esac
run_root=${HH17_EVIDENCE_ROOT:-${TMPDIR:-/tmp}}
run_dir=$(mktemp -d "$run_root/hh17-persistence.XXXXXXXX")
printf 'TASK17_RUN_DIR=%s\n' "$run_dir"
cp "$source_dir/hhLearnDelta.sig" "$source_dir/hhLearnDelta.sml" "$run_dir/"
cp "$source_dir/hhDeltaIO.sig" "$source_dir/hhDeltaIO.sml" "$run_dir/"
cp "$source_dir/delta-codec-test/hhAuthority.sig" \
  "$source_dir/delta-codec-test/hhAuthority.sml" "$run_dir/"
cp "$here/selftest.sml" "$run_dir/"
cat > "$run_dir/Holmakefile" <<MAKE
INCLUDES = $HOLDIR/src/holyhammer $HOLDIR/src/AI/machine_learning/reference
hhLearnDelta.uo: hhAuthority.uo
selftest.uo: hhLearnDelta.uo hhAuthority.uo hhDeltaIO.uo
MAKE
seal() {
  sha256sum "$run_dir/hhLearnDelta.sig" "$run_dir/hhLearnDelta.sml" \
    "$run_dir/hhDeltaIO.sig" "$run_dir/hhDeltaIO.sml" \
    "$run_dir/hhAuthority.sig" "$run_dir/hhAuthority.sml" \
    "$run_dir/selftest.sml" "$here/run.sh" "$here/rebase-paths.py" \
    "$HHDELTA_INPUT/observations.tsv" "$HHDELTA_PATHS" \
    "$HHDELTA_THEORIES" "$HOLDIR/bin/Holmake" "$HOLDIR/bin/hol" \
    "$HH17_HOLSTATE"
}
seal > "$run_dir/inputs.before"
finish() {
  result=$?
  trap - EXIT
  set +e
  if seal > "$run_dir/inputs.after" &&
     cmp -s "$run_dir/inputs.before" "$run_dir/inputs.after"; then
    seal_status=match
  else
    seal_status=failed
    test "$result" -ne 0 || result=1
  fi
  if ! printf 'exit_status=%s\ninput_seal=%s\n' "$result" "$seal_status" \
      > "$run_dir/status"; then
    echo "could not write run status" >&2
    result=1
  fi
  printf 'TASK17_RUN_DIR=%s\n' "$run_dir"
  exit "$result"
}
trap finish EXIT
export HOLDIR HH17_HOLSTATE HHDELTA_INPUT HHDELTA_PATHS HHDELTA_THEORIES
export TMPDIR="$run_dir"
cd "$run_dir"
"$HOLDIR/bin/Holmake" "--holstate=$HH17_HOLSTATE" selftest.uo
if test "$HH17_N" = both; then cases="1024 8192"; else cases="$HH17_N"; fi
for count in $cases; do
  export HH17_N="$count" HH17_SNAPSHOT="$run_dir/snapshot-$count"
  printf 'TASK17_CASE n=%s\n' "$count"
  /usr/bin/time -f 'TASK17_PROCESS_MAX_RSS_KB=%M' \
    "$HOLDIR/bin/hol" --gcthreads=1 --maxheap=4096 run \
    "--holstate=$HH17_HOLSTATE" selftest
done
