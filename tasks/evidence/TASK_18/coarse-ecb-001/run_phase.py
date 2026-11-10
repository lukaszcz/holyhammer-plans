"""Retained serial phase runner. Root native lane grant remains required."""
from pathlib import Path
import hashlib
import json
import subprocess
import sys
HERE=Path(__file__).resolve().parent
SHARED=Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task18-lifecycle/.agent-files/task18-coalesced-reader-runtime-001')
sys.path.insert(0,str(SHARED/'boundary'))
import controller

OUTPUTS={'build-state':['materials/hh-role.state'],
         'export-image':['materials/hh-role.exe'],
         'M-diagnostic':[], 'M-verification':[]}

def read(path): return json.loads(Path(path).read_text())
def digest(path): return controller.sha(Path(path))
def verify_inputs():
    frozen=read(HERE/'frozen-inputs.json')
    controller.require(digest(HERE/'frozen-inputs.json')==
        read(HERE/'frozen-inputs-seal.json')['sha256'],'input seal drift')
    binding=read(HERE/'runtime-binding.json')
    a=Path(binding['source_root'])
    revision=subprocess.check_output(['git','rev-parse','HEAD'],cwd=a,
                                     text=True).strip()
    status=subprocess.check_output(
        ['git','status','--porcelain','--untracked-files=no','--',
         'src/holyhammer','src/AI/machine_learning/mlFeature.sml',
         'src/AI/machine_learning/mlFeature.sig',
         'src/AI/machine_learning/mlThmData.sml',
         'src/AI/machine_learning/mlThmData.sig'],cwd=a,text=True)
    controller.require(revision==binding['source_revision'] and not status,
                       'final committed source revision/tree drift')
    for path,sha in frozen['files'].items():
        controller.require(digest(path)==sha,'input drift: '+path)

def verify_completed(commands,count,in_flight=None):
    order=list(commands)
    controller.require(in_flight is None or (count<len(order) and order[count]==in_flight),
                       'invalid in-flight phase')
    for i,name in enumerate(order):
        base=HERE/'rows'/name
        if i<count:
            marker=base.with_suffix('.done')
            controller.require(marker.exists(),'missing completed phase: '+name)
            hashes=read(marker)
            expected={str(base.with_suffix(s)) for s in ['.started','.log','.resources','.json']}
            controller.require(isinstance(hashes,dict) and set(hashes)==expected,'completed receipt shape: '+name)
            for path,sha in hashes.items():
                controller.require(digest(path)==sha,'completed receipt drift: '+name)
            images=read(base.with_suffix('.json')).get('images')
            expected_images={str(HERE/path) for path in OUTPUTS[name]}
            controller.require(isinstance(images,dict) and set(images)==expected_images,
                               'produced image receipt shape: '+name)
            for path,sha in images.items():
                controller.require(digest(path)==sha,'produced image drift: '+name)
        else:
            controller.require(not base.with_suffix('.done').exists() and
                (name==in_flight or not base.with_suffix('.started').exists()),
                'interrupted/nonprefix phase retained: '+name)

def main(name):
    commands=read(HERE/'commands.json');order=list(commands)
    controller.require(name in order,'undeclared phase')
    index=order.index(name);base=HERE/'rows'/name
    verify_inputs();verify_completed(commands,index)
    controller.require(not base.with_suffix('.started').exists(),'started phase never retried')
    policy=dict(min_free_disk_bytes=8589934592,min_available_memory_bytes=8589934592,
                max_rss_kib=8388608,hard_budget_seconds=7200)
    controller.preflight(HERE,policy)
    controller.put(base.with_suffix('.started'),dict(command=commands[name]))
    receipt=controller.execute(commands[name],base.with_suffix('.log'),base.with_suffix('.resources'),timeout=600)
    receipt['images']={str(HERE/path):digest(HERE/path) for path in OUTPUTS[name]} if receipt['returncode']==0 else {}
    controller.put(base.with_suffix('.json'),receipt)
    controller.require(receipt['returncode']==0 and not any(receipt[k] for k in
        ['timed_out','interrupted','oom']) and receipt['max_rss_kib']<=8388608 and
        0<receipt['finished_ns']-receipt['started_ns']<=600*10**9,'failed phase retained')
    verify_inputs();verify_completed(commands,index,in_flight=name)
    controller.put(base.with_suffix('.done'),{str(base.with_suffix(s)):digest(base.with_suffix(s))
        for s in ['.started','.log','.resources','.json']})
    verify_completed(commands,index+1)
    if index+1==len(order): verify_inputs()

if __name__=='__main__':
    if sys.argv[1]=='verify':
        commands=read(HERE/'commands.json')
        verify_inputs();verify_completed(commands,len(commands))
    else: main(sys.argv[1])
