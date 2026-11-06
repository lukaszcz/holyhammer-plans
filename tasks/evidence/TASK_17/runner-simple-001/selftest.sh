#!/bin/sh
# Synthetic runner smoke test: does not run HOL or the integration runtime.
set -eu
: "${BENCH_RUNNER:?set BENCH_RUNNER to the benchmark run.sh}"
root=$(mktemp -d /tmp/task17-simple-runner.XXXXXXXX)
mkdir -p "$root/runtime/bin" "$root/input"
printf 'heap\n' > "$root/runtime/alternate.state"
printf 'fixture\n' > "$root/input/observations.tsv"
printf 'paths\n' > "$root/paths"
printf 'theories\n' > "$root/theories"
cat > "$root/runtime/bin/Holmake" <<'SH'
#!/bin/sh
[ "$1" = "--holstate=$HH17_HOLSTATE" ] && [ "$2" = selftest.uo ]
SH
cat > "$root/runtime/bin/hol" <<'SH'
#!/bin/sh
found=no
for argument in "$@"; do
  [ "$argument" = "--holstate=$HH17_HOLSTATE" ] && found=yes
done
[ "$found" = yes ] || exit 42
[ "${FAKE_FAIL:-0}" != 1 ]
SH
chmod +x "$root/runtime/bin/Holmake" "$root/runtime/bin/hol"
export HOLDIR="$root/runtime" HH17_HOLSTATE="$root/runtime/alternate.state"
export HHDELTA_INPUT="$root/input" HHDELTA_PATHS="$root/paths"
export HHDELTA_THEORIES="$root/theories" HH17_EVIDENCE_ROOT="$root"
export HH17_N=1024
if FAKE_FAIL=1 "$BENCH_RUNNER" > "$root/fail.log" 2>&1; then
  echo "expected synthetic failure" >&2
  exit 1
fi
FAKE_FAIL=0 "$BENCH_RUNNER" > "$root/success.log" 2>&1
fail_dir=$(sed -n 's/^TASK17_RUN_DIR=//p' "$root/fail.log" | tail -1)
good_dir=$(sed -n 's/^TASK17_RUN_DIR=//p' "$root/success.log" | tail -1)
[ -n "$fail_dir" ] && [ -n "$good_dir" ] && [ "$fail_dir" != "$good_dir" ]
cmp "$fail_dir/inputs.before" "$fail_dir/inputs.after"
cmp "$good_dir/inputs.before" "$good_dir/inputs.after"
grep -q 'input_seal=match' "$fail_dir/status"
grep -q 'input_seal=match' "$good_dir/status"
grep -q 'exit_status=1' "$fail_dir/status"
grep -q 'exit_status=0' "$good_dir/status"
printf 'PASS failed run retained with matching receipts\n'
printf 'PASS fresh restart uses a different retained output directory\n'
printf 'PASS build and run receive the same overridden heap\n'
printf 'fixture root: %s\n' "$root"
