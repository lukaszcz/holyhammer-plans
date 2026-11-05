#!/bin/sh
set -eu
root=/home/lukasz/work/HOL/worktrees/holyhammer
lower=$root/.agent-files/task05-integration-002
candidate=$root/.agent-files/task08-explicit-fix
receipt=$root/.agent-files/tasks/evidence/TASK_08/explicit-run-003
scratch=/tmp/task08-explicit-run-003
mkdir "$scratch"
mkdir "$scratch/upper" "$scratch/work" "$scratch/merged" "$scratch/private-tmp"
mount -t overlay overlay -o "lowerdir=$lower,upperdir=$scratch/upper,workdir=$scratch/work" "$scratch/merged"
trap 'umount "$scratch/merged"' EXIT
while IFS= read -r path; do
 [ -n "$path" ] || continue
 mkdir -p "$scratch/merged/${path%/*}"
 cp "$candidate/$path" "$scratch/merged/$path"
 cmp "$candidate/$path" "$scratch/merged/$path"
done < "$root/.agent-files/tasks/evidence/TASK_08/explicit-runner-proposal-003/candidate-paths.txt"
fixture="$root/.agent-files/tasks/evidence/TASK_08/explicit-fixture-stage-003"
mkdir "$scratch/merged/src/holyhammer/task08_explicit_test"
for path in selftest.sml Holmakefile; do
 cp "$fixture/$path" "$scratch/merged/src/holyhammer/task08_explicit_test/$path"
 cmp "$fixture/$path" "$scratch/merged/src/holyhammer/task08_explicit_test/$path"
done
bwrap --die-with-parent --unshare-pid \
 --cap-drop CAP_DAC_OVERRIDE --cap-drop CAP_DAC_READ_SEARCH --ro-bind / / \
 --bind "$scratch/merged" "$lower" --bind "$scratch/private-tmp" /tmp \
 --bind "$receipt" "$receipt" \
 --proc /proc --dev-bind /dev/null /dev/null --dev-bind /dev/urandom /dev/urandom \
 --chdir "$lower/src/holyhammer" /usr/bin/setpriv \
 --bounding-set=-dac_override,-dac_read_search --no-new-privs /bin/sh -c '
 set -eu
 export HOME=/tmp/home TMPDIR=/tmp HOL4_HAMMER_DIR=/tmp/state HOL4_SCRATCH=/tmp/scratch
 mkdir -p "$HOME" "$HOL4_HAMMER_DIR" "$HOL4_SCRATCH"
 /usr/bin/python3 -c '"'"'import os,sys
p="/tmp/task07-dac-check"; os.mkdir(p,0o700)
try:
 f=os.open(p+"/must-pass",os.O_CREAT|os.O_WRONLY,0o600); os.close(f)
 os.unlink(p+"/must-pass"); os.chmod(p,0o500)
 fields=dict(line.split(":",1) for line in open("/proc/self/status") if ":" in line)
 effective=int(fields["CapEff"].strip(),16); bound=int(fields["CapBnd"].strip(),16)
 print("TASK07 CapEff",hex(effective),"CapBnd",hex(bound))
 if (effective | bound) & 6: sys.exit("DAC capabilities remain effective or bounded")
 try: f=os.open(p+"/must-fail",os.O_CREAT|os.O_WRONLY,0o600)
 except PermissionError: print("TASK07 DAC denial confirmed")
 else: os.close(f); os.unlink(p+"/must-fail"); sys.exit("DAC denial failed")
finally: os.chmod(p,0o700); os.rmdir(p)'"'"'
 mkdir /tmp/task07-bin
 ln -s /usr/local/bin/poly /tmp/task07-bin/poly
 PATH=/usr/bin:/bin:/tmp/task07-bin
 export PATH
 if [ "$(command -v poly)" != /tmp/task07-bin/poly ]; then
   echo "unexpected Poly/ML resolution" >&2
   exit 1
 fi
 unset HOL4_HOLYHAMMER_EXTENDED_SELFTEST
 unset TASK07_PROBE_CONTROLS
 cd "$1/src/AI/machine_learning"
 for target in mlFeature.ui mlFeature.uo mlThmData.ui mlThmData.uo mlNearestNeighbor.ui mlNearestNeighbor.uo; do
   "$1/bin/Holmake" --nolmbc --no_prereqs --holstate="$1/bin/hol.state" "$target"
 done
 cd "$1/src/holyhammer"
 for target in hhDirectKnn.uo hhReconstruct.uo hhScheduleCore.uo hhSchedule.uo holyHammer.uo; do
   "$1/bin/Holmake" --nolmbc --no_prereqs --holstate="$1/bin/hol.state" "$target"
 done
 export TASK07_PRINTER="$1/src/holyhammer/test-data/runner-print-e.sh"
 cd "$1/src/holyhammer/task08_explicit_test"
 "$1/bin/Holmake" --nolmbc --no_prereqs --holstate="$1/bin/hol.state" selftest.exe
 /usr/bin/python3 -B "$2/direct-closure.py" "$1" "$3/loader-before.json" "$4" "$5"
 ./selftest.exe
 /usr/bin/python3 -B "$2/direct-closure.py" "$1" "$3/loader-after.json" "$4" "$5"
 cmp "$3/loader-before.json" "$3/loader-after.json"
 /usr/bin/python3 -B "$2/verify_sources.py" "$6" "$1" "$2/candidate-paths.txt" "$3/sources-after.json"
 ' sh "$lower" "$root/.agent-files/tasks/evidence/TASK_08/explicit-runner-proposal-003" "$receipt" "$candidate/tools/task04-qualification/loader_closure.py" "$TASK07_CLOSURE_SHA" "$candidate"
