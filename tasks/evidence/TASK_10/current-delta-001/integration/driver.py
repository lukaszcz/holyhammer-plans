import fcntl,hashlib,json,os,shlex,signal,subprocess
from pathlib import Path
w=Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task10-current'); a=w.parent; r=a/'task05-integration-002'; e=a/'tasks/evidence/TASK_09'; out=w/'.task10-check/integration';out.mkdir(mode=0o700)
for name in ('upper','work','merged','tmp'):(out/name).mkdir(mode=0o700)
files=['src/holyhammer/Holmakefile','src/holyhammer/hhReconstruct.sig','src/holyhammer/hhReconstruct.sml','src/holyhammer/selftest.sml','src/holyhammer/README','src/holyhammer/README-delta.md','src/holyhammer/hhLearnDelta.sig','src/holyhammer/hhLearnDelta.sml','src/holyhammer/hhLearnDeltaSelftest.sml','src/holyhammer/delta-test/Holmakefile','src/holyhammer/delta-test/selftest.sml','src/holyhammer/delta-bench/Holmakefile','src/holyhammer/delta-bench/selftest.sml','src/holyhammer/delta-fixture/Holmakefile','src/holyhammer/delta-fixture/selftest.sml']
h=lambda p:hashlib.sha256(p.read_bytes()).hexdigest();pins={name:h(w/name) for name in files};(out/'source-hashes.json').write_text(json.dumps(pins,indent=2)+'\n');q=shlex.quote
copies=[]
for name in files:
 copies.append('mkdir -p '+q(str((r/name).parent)))
 copies.append('cp '+q(str(w/name))+' '+q(str(r/name)))
 copies.append('cmp '+q(str(w/name))+' '+q(str(r/name)))
checks=['cmp '+q(str(w/name))+' '+q(str(r/name)) for name in files]
echeck='test ! -e "$HOLDIR/etc/hammer-config"; test ! -e /tmp/home/.hol4/hammer/config; test "$(sha256sum "$HOL4_EPROVER_EXECUTABLE" | cut -d " " -f1)" = 3a471eff44535f9ac18f3f80e48fbce7589922d79e493c1baa8545ae449b3ebc'
inner='set -eu; mkdir /tmp/home /tmp/state /tmp/scratch; '+echeck+'; '+'; '.join(copies)+'; cd "$HOLDIR"; "$HOLDIR/bin/build" -t --seq=tools/sequences/upto-parallel; '+'; '.join(checks)+'; '+echeck+'; grep -E "^delta: human observation rejects novel oracle[ .]*OK[[:space:]]*$" "$HOLDIR/src/holyhammer/selftest.log"; grep -E "^delta: disk marker remains accepted[ .]*OK[[:space:]]*$" "$HOLDIR/src/holyhammer/selftest.log"; grep -E "^runner smoke e[ .]*OK[[:space:]]*$" "$HOLDIR/src/holyhammer/selftest.log"; cp "$HOLDIR/src/holyhammer/selftest.log" '+q(str(out/'holyhammer-selftest.log'))
outer='set -eu; mount -t overlay overlay -o "$1" "$2"; merged=$2; trap \'umount "$merged"\' EXIT; shift 2; "$@"'
opt='lowerdir='+str(e/'it-cache-integration-001/upper')+':'+str(e/'warm-combined-integration-run-002/upper')+':/tmp/task07-profile-candidate-overlay-003/upper:/tmp/task09-warm-continuation-run-002/upper:/tmp/task09-warm-integration-run-002/upper:'+str(r)+',upperdir='+str(out/'upper')+',workdir='+str(out/'work')
bw=['/usr/bin/bwrap','--die-with-parent','--unshare-pid','--cap-drop','CAP_DAC_OVERRIDE','--cap-drop','CAP_DAC_READ_SEARCH','--ro-bind','/','/','--bind',str(out/'merged'),str(r),'--bind',str(out),str(out),'--bind',str(out/'tmp'),'/tmp','--proc','/proc','--dev-bind','/dev/null','/dev/null','--dev-bind','/dev/urandom','/dev/urandom','--chdir',str(r),'/usr/bin/setpriv','--bounding-set=-dac_override,-dac_read_search','--no-new-privs','/bin/sh','-c',inner]
cmd=['/usr/bin/unshare','--user','--map-root-user','--mount','--propagation','private','/bin/sh','-c',outer,'sh',opt,str(out/'merged'),*bw];env={'PATH':'/usr/local/bin:/usr/bin:/bin','LC_ALL':'C','TZ':'UTC','HOME':'/tmp/home','TMPDIR':'/tmp','HOLDIR':str(r),'HOL4_HAMMER_DIR':'/tmp/state','HOL4_SCRATCH':'/tmp/scratch','HOL4_EPROVER_EXECUTABLE':'/home/lukasz/.hol4/hammer/provers/e-3.2/arm64-linux/eprover'};(out/'command.json').write_text(json.dumps({'argv':cmd,'env':env,'cwd':str(r),'timeout':7200},indent=2)+'\n')
fd=os.open(a/'tasks/evidence/TASK_07/profile-build-candidate-ledger-003/.outer.lock',os.O_RDONLY);fcntl.flock(fd,fcntl.LOCK_EX|fcntl.LOCK_NB)
with (out/'output.log').open('w') as log:
 p=subprocess.Popen(cmd,cwd=str(r),env=env,stdout=log,stderr=subprocess.STDOUT,start_new_session=True)
 try:status=p.wait(timeout=7200)
 except subprocess.TimeoutExpired:
  os.killpg(p.pid,signal.SIGTERM)
  try:p.wait(timeout=15)
  except subprocess.TimeoutExpired:os.killpg(p.pid,signal.SIGKILL);p.wait()
  status='timeout'
for name,digest in pins.items():
 if h(w/name)!=digest:raise RuntimeError('source drift: '+name)
(out/'result.json').write_text(json.dumps({'returncode':status})+'\n');os.close(fd);print('integration returncode',status,flush=True);raise SystemExit(0 if status == 0 else 1)
