#!/bin/sh
set -eu
root=/home/lukasz/work/HOL/worktrees/holyhammer
lower=$root/.agent-files/task05-integration-002
candidate=$root/.agent-files/task07-cache-exact-worktree
receipt=$root/.agent-files/tasks/evidence/TASK_07/cache-exact-integration-run-002
scratch=/tmp/task07-cache-exact-integration-run-002
mkdir "$scratch"
mkdir "$scratch/upper" "$scratch/work" "$scratch/merged" "$scratch/private-tmp"
mount -t overlay overlay -o "lowerdir=$lower,upperdir=$scratch/upper,workdir=$scratch/work" "$scratch/merged"
trap 'umount "$scratch/merged"' EXIT
while IFS= read -r path; do
 [ -n "$path" ] || continue
 mkdir -p "$scratch/merged/${path%/*}"
 cp "$candidate/$path" "$scratch/merged/$path"
 cmp "$candidate/$path" "$scratch/merged/$path"
done < "$root/.agent-files/tasks/evidence/TASK_07/cache-exact-integration-runner-002/candidate-paths.txt"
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
 export HOLDIR="$1"
 cd "$1"
 echo "TASK07 INTEGRATION BUILD START"
 "$1/bin/build" -t --seq=tools/sequences/upto-parallel
 echo "TASK07 INTEGRATION BUILD FINISHED"
 cp "$1/src/holyhammer/selftest.log" "$3/selftest.log"
 cp "$1/src/AI/machine_learning/ai-ml-selftest.log" "$3/ai-ml-selftest.log"
 /usr/bin/python3 -c '"'"'import pathlib,sys
p=pathlib.Path(sys.argv[1]); s=p.read_text(errors="replace")
markers=["ordinary public direct kNN exports exact premises",
         "ordinary public direct kNN proves a kernel theorem",
         "HolyHammer routine Phase4 smoke set is complete",
         "reference and direct agree after alpha cache poisoning"]
if any(m not in s for m in markers): sys.exit("candidate selftest marker missing")'"'"' "$3/selftest.log"
 /usr/bin/python3 -c '"'"'import pathlib,sys
s=pathlib.Path(sys.argv[1]).read_text(errors="replace")
for marker in ("Testing captured mlFeature extraction", "Testing ancestor theorem-data cache freshness"):
 if marker not in s: sys.exit("machine-learning selftest marker missing")'"'"' "$3/ai-ml-selftest.log"
 /usr/bin/python3 -B "$2/verify_sources.py" "$6" "$1" "$2/candidate-paths.txt" "$3/sources-after.json"
 /usr/bin/python3 -B "$2/closure-check.py" "$1" "$3/loader-after.json" "$4" "$5"
 ' sh "$lower" "$root/.agent-files/tasks/evidence/TASK_07/cache-exact-integration-runner-002" "$receipt" "$candidate/tools/task04-qualification/loader_closure.py" "$TASK07_CLOSURE_SHA" "$candidate"
