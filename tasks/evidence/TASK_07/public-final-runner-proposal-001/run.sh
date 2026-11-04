#!/bin/sh
set -eu
root=/home/lukasz/work/HOL/worktrees/holyhammer
lower=$root/.agent-files/task05-integration-002
candidate=$root/.agent-files/task07-cache-exact-worktree
receipt=$root/.agent-files/tasks/evidence/TASK_07/public-final-run-001
scratch=/tmp/task07-public-final-run-001
mkdir "$scratch"
mkdir "$scratch/upper" "$scratch/work" "$scratch/merged" "$scratch/private-tmp"
mount -t overlay overlay -o "lowerdir=$lower,upperdir=$scratch/upper,workdir=$scratch/work" "$scratch/merged"
trap 'umount "$scratch/merged"' EXIT
while IFS= read -r path; do
 [ -n "$path" ] || continue
 mkdir -p "$scratch/merged/${path%/*}"
 cp "$candidate/$path" "$scratch/merged/$path"
 cmp "$candidate/$path" "$scratch/merged/$path"
done < "$root/.agent-files/tasks/evidence/TASK_07/public-final-runner-proposal-001/candidate-paths.txt"
/usr/bin/python3 -B "$candidate/src/holyhammer/reference-direct/instrumentation/prepare.py" \
 "$candidate/src/holyhammer" "$scratch/instrumented" > "$receipt/instrumented.json"
/usr/bin/python3 -B "$root/.agent-files/tasks/evidence/TASK_07/public-final-fixture-proposal-001/derive.py" \
 "$scratch/instrumented" "$scratch/derived"
for name in hhLearn.sml hhLearnStore.sml hhLearnCache.sml hhLearnBase.sml hhPreparation.sml; do
 cp "$scratch/instrumented/$name" "$scratch/merged/src/holyhammer/$name"
done
for name in hhLearnSession.sml Task07Probe.sml selftest.sml; do
 cp "$scratch/derived/$name" "$scratch/merged/src/holyhammer/$name"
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
 export HOL4_HOLYHAMMER_EXTENDED_SELFTEST=task21
 export TASK07_PROBE_CONTROLS=1
 export TASK07_PRINTER="$1/src/holyhammer/test-data/runner-print-e.sh"
 cd "$1/src/AI/machine_learning"
 for target in mlFeature.ui mlFeature.uo mlThmData.ui mlThmData.uo mlNearestNeighbor.ui mlNearestNeighbor.uo; do
   "$1/bin/Holmake" --nolmbc --no_prereqs --holstate="$1/bin/hol.state" "$target"
 done
 cd "$1/src/holyhammer"
 for target in Task07Probe.uo hhPreparation.uo hhLearnStore.uo hhLearn.uo hhLearnCache.uo hhLearnBase.uo hhLearnSession.uo hhDirectKnn.uo hhReconstruct.uo hhScheduleCore.uo hhSchedule.uo holyHammer.uo selftest.uo; do
   "$1/bin/Holmake" --nolmbc --no_prereqs --holstate="$1/bin/hol.state" "$target"
 done
 rm -f selftest.exe
 "$1/bin/Holmake" --nolmbc --no_prereqs --holstate="$1/bin/hol.state" selftest.exe
 /usr/bin/python3 -B "$2/closure-check.py" "$1" "$3/loader-before.json" "$4" "$5"
 ./selftest.exe
 /usr/bin/python3 -B "$2/closure-check.py" "$1" "$3/loader-after.json" "$4" "$5"
 cmp "$3/loader-before.json" "$3/loader-after.json"
 /usr/bin/python3 -B "$2/verify_sources.py" "$6" "$1" "$2/candidate-paths.txt" "$3/sources-after.json"
 ' sh "$lower" "$root/.agent-files/tasks/evidence/TASK_07/public-final-runner-proposal-001" "$receipt" "$candidate/tools/task04-qualification/loader_closure.py" "$TASK07_CLOSURE_SHA" "$candidate"
