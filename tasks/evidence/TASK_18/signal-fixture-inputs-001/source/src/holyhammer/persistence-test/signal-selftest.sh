#!/bin/sh
# A signalled parent must not remove files a foreground child may still use.
set -eu
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
source_dir=$(CDPATH= cd -- "$here/.." && pwd)
root=$(mktemp -d "${TMPDIR:-/tmp}/hh-persistence-signal.XXXXXXXX")
trap 'rm -rf "$root"' 0
trap 'trap - 0; exit 129' HUP
trap 'trap - 0; exit 130' INT
trap 'trap - 0; exit 143' TERM
# Runners read/copy installation sources before reaching the fake compiler.
mkdir -p "$root/fake/bin" "$root/fake/src"
ln -s "$source_dir" "$root/fake/src/holyhammer"
cat > "$root/fake/bin/Holmake" <<'FAKE'
#!/bin/sh
: > "$TASK17_SIGNAL_READY"
sleep 1
FAKE
chmod +x "$root/fake/bin/Holmake"
for script in persistence-test/run.sh delta-codec-test/run.sh \
              delta-integration-test/run.sh \
              delta-integration-test/run-restart.sh
 do
  case_dir=$root/$(basename "$(dirname "$script")")-$(basename "$script")
  mkdir "$case_dir"
  HOLDIR="$root/fake" TMPDIR="$case_dir" TASK17_SIGNAL_READY="$case_dir/ready" \
    HHDELTA_SOURCE="$source_dir" HHDELTA_AUTHORITY_SOURCE="$source_dir" \
    "$source_dir/$script" > "$case_dir/output" 2>&1 &
  pid=$!
  attempts=0
  while [ ! -f "$case_dir/ready" ] && [ "$attempts" -lt 200 ]; do
    sleep 0.02
    attempts=$((attempts + 1))
  done
  if [ ! -f "$case_dir/ready" ]; then
    kill -TERM "$pid" 2>/dev/null || :
    wait "$pid" 2>/dev/null || :
    sleep 1
    echo "signal fixture failed to start: $script" >&2
    exit 1
  fi
  if ! kill -TERM "$pid" 2>/dev/null; then
    sleep 1
    echo "runner exited before the signal: $script" >&2
    exit 1
  fi
  if wait "$pid"; then
    echo "signalled runner returned success: $script" >&2
    exit 1
  else
    status=$?
  fi
  # The fake child exits on its own; wait before checking or cleaning up.
  sleep 1
  retained=$(sed -n 's/^Interrupted; retained test stage: //p' \
    "$case_dir/output")
  if [ "$status" -ne 143 ] || [ -z "$retained" ] || [ ! -d "$retained" ]; then
    echo "signalled runner did not preserve its stage: $script" >&2
    exit 1
  fi
  printf 'Signal preservation: %s OK\n' "$script"
done
